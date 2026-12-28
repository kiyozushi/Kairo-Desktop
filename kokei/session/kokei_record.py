"""Kōkei recorder. A second invocation asks the owner to finalise its own clip."""
import fcntl
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess as sp
import sys
from datetime import datetime

TITLE = 'Kōkei / Recorder'


def notify(message):
    print(message, file=sys.stderr, flush=True)
    try:
        sp.run(['notify-send', '-a', TITLE, TITLE, message], timeout=2, check=False)
    except (OSError, sp.TimeoutExpired):
        pass


def choose():
    outputs = json.loads(sp.check_output(['niri', 'msg', '-j', 'outputs'], timeout=5))
    sink = ''
    if shutil.which('pactl'):
        try:
            result = sp.run(['pactl', 'get-default-sink'], capture_output=True,
                            text=True, timeout=2)
            if not result.returncode:
                sink = result.stdout.strip()
        except (OSError, sp.TimeoutExpired):
            pass
    choices = {}
    for name, info in sorted(outputs.items()):
        if info.get('current_mode') is None:
            continue
        choices[f'{name}   /   Video only'] = (name, '')
        if sink:
            choices[f'{name}   /   Desktop audio'] = (name, sink + '.monitor')
    if not choices:
        raise RuntimeError('No active Niri display found.')
    menu = sp.run(['fuzzel', '--dmenu', '--prompt=Kōkei / Record > ',
                   '--font=DotMatrix Mono:size=13', '--background=101012ff',
                   '--text-color=fff8ebff', '--selection-color=ff4937ff',
                   '--selection-text-color=101012ff', '--border-radius=0'],
                  input='\n'.join(choices) + '\n', stdout=sp.PIPE, text=True)
    if menu.returncode not in (0, 1, 2):
        raise RuntimeError('Could not open the recording menu.')
    return choices.get(menu.stdout.rstrip('\n')) if not menu.returncode else None


def record(control, output, audio):
    folder = Path.home() / 'Videos' / 'Kōkei'
    folder.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime('%Y-%m-%d_%H-%M-%S-%f')
    clip = folder / f'Kokei-{stamp}.mp4'
    cmd = ['wf-recorder', '-o', output, '-f', str(clip)]
    if audio:
        cmd.append('--audio=' + audio)
    stopping = False
    with sp.Popen(cmd, stdin=sp.DEVNULL) as child:
        try:
            try:
                child.wait(timeout=0.6)
            except sp.TimeoutExpired:
                notify(f'Recording {output} · Press the recording shortcut again to stop')
            while child.poll() is None:
                if os.fstat(control.fileno()).st_size:
                    stopping = True
                    break
                try:
                    child.wait(timeout=0.25)
                except sp.TimeoutExpired:
                    pass
        finally:
            if child.poll() is None:
                child.send_signal(signal.SIGINT)
                try:
                    child.wait(timeout=15)
                except sp.TimeoutExpired:
                    child.kill()
                    child.wait()
                    raise RuntimeError('Recorder timed out while saving. Check ' + str(clip))
    if clip.exists() and not clip.stat().st_size:
        clip.unlink()
    if not clip.is_file():
        raise RuntimeError('No video saved. Check the selected display and audio source.')
    probe = sp.run(['ffprobe', '-v', 'error', '-show_entries', 'stream=codec_type',
                    '-of', 'csv=p=0', str(clip)], capture_output=True, text=True, timeout=10)
    streams = probe.stdout.splitlines()
    if probe.returncode or 'video' not in streams:
        raise RuntimeError('Could not verify recording. Check ' + str(clip))
    if audio and 'audio' not in streams:
        notify('Desktop audio missing. Video saved to ' + str(clip))
    elif child.returncode and not (stopping and child.returncode in (-signal.SIGINT, 130, 255)):
        notify('Recording ended unexpectedly. Check ' + str(clip))
    else:
        notify('Saved to ' + str(clip))


def main():
    os.umask(0o077)
    runtime = os.getenv('XDG_RUNTIME_DIR')
    if not runtime:
        raise RuntimeError('Run the recorder inside Kōkei.')
    # The lock belongs to the controller, never a saved or reused PID.
    # A second invocation writes one byte to request a graceful stop.
    path = Path(runtime) / 'kokei-recorder.lock'
    with path.open('ab', buffering=0) as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            lock.write(b'1')
            return
        lock.truncate(0)
        for program in ('wf-recorder', 'ffprobe', 'fuzzel', 'niri'):
            if not shutil.which(program):
                raise RuntimeError(f'Missing {program}. Run the Kōkei installer update.')
        choice = choose()
        if choice and not os.fstat(lock.fileno()).st_size:
            record(lock, *choice)


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, sp.SubprocessError) as exc:
        notify(str(exc))
        sys.exit(1)

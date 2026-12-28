def kokei_menu():
    global colors, last_screen

    original_colors = colors
    rolls = [
        ("Signal", "Tokyo", "ff4937"),
        ("Phosphor", "Kyoto", "76edaf"),
        ("Amber", "Ninenzaka", "ffb345"),
        ("Carbon", "Tokyo", "dedede"),
        ("Blueprint", "Minamiaoyama", "78caff"),
        ("Thermal", "Shirakawa", "ffeccc"),
    ]

    selected = 0
    roll_changed = False
    position = 0
    login_theme = False

    def colors():
        return (
            rolls[selected][2],
            "fff8eb",
            "101012",
            "59332e",
        )

    globals()["colors"] = colors

    def draw():
        a, b, _, _ = colors()

        header("kokei  /  " + ("preview" if preview else "setup"))

        installed = (
            home / ".local/share/kairo-kokei-alpha1"
            / ".kokei-alpha1"
        ).is_file()

        emit(pair(
            tone("Kairo Kōkei · Alpha 01", b, True),
            tone("Installed" if installed else "New installation", a),
            width()
        ))

        emit(tone("Industrial / Photographic", muted))
        emit(tone("Preview only · no changes" if preview else "Live installer", a, True))
        emit()

        data = [
            ("1", "Check system", "read only"),
            ("2", "Choose roll", rolls[selected][0] if roll_changed else "Keep current / default"),
            ("3", "Install", "new session"),
            ("4", "Update", "from this folder"),
            ("5", "Signal login theme",
             "enabled" if login_theme else "optional / off"),
            ("6", "Uninstall", "archive files"),
            ("Q", "Exit", ""),
        ]

        box([
            (
                option(n, label, i == position, a),
                tone(hint, a if i == position else muted)
            )
            for i, (n, label, hint) in enumerate(data)
        ])

        emit()
        dots = " ".join(tone("●", r[2]) for r in rolls)

        emit(pair(
            tone("↑ ↓ Move   Enter Select   Q Exit", muted),
            dots,
            width()
        ))

    def choose_roll():
        nonlocal selected, roll_changed
        original = selected

        def draw_rolls():
            header("kokei  /  contact sheet")
            emit(tone("Choose your starting exposure", "fff8eb", True))
            emit()

            box([
                (
                    option(f"{i+1:02}", name, i == selected, ink),
                    tone(place + "  ●", ink)
                )
                for i, (name, place, ink) in enumerate(rolls)
            ])

            emit()
            emit(tone(
                "All six exposures included",
                rolls[selected][2]
            ))
            emit(tone(
                "↑ ↓ Preview   Enter Choose   Esc Back",
                muted
            ))

        while True:
            paint(draw_rolls)
            key = keypress()

            if key in ("back", "q", "quit"):
                selected = original
                return

            if key == "enter":
                roll_changed = True
                return

            if key in "123456" and len(key) == 1:
                selected = int(key) - 1
            else:
                selected = nav(selected, key, 6)

    print("\033[?1049h\033[?25l", end="", flush=True)
    last_screen = None

    try:
        while True:
            paint(draw)
            key = keypress()

            if key in ("q", "quit", "back", "0"):
                return

            if key in "123456" and len(key) == 1:
                position = int(key) - 1
                continue

            if key != "enter":
                position = nav(position, key, 7)
                continue

            if position == 6:
                return

            if position == 1:
                choose_roll()
                continue

            if position == 4:
                login_theme = not login_theme
                continue

            if not preview:
                import subprocess

                commands = {
                    0: ["bash", str(src / "kokei/install.sh"), "--check"],
                    2: [sys.executable, str(src / "kokei/transaction.py"), "install"],
                    3: [sys.executable, str(src / "kokei/transaction.py"), "update"],
                    5: [sys.executable, str(src / "kokei/uninstall.py")],
                }

                if position in commands:
                    print("\033[?25h\033[?1049l", end="", flush=True)

                    try:
                        print("\nKairo Kōkei / Live setup\n")

                        if position in (2, 3):
                            answer = input("Log out of Kōkei before deployment. Continue? [y/N] ")
                            if answer.lower() != "y":
                                continue

                        result = subprocess.run(commands[position])

                        if result.returncode == 0 and position in (2, 3):
                            engine = home / ".local/share/kairo-kokei-alpha1/rolls.py"
                            choice = str(selected + 1) if roll_changed else "init"
                            result = subprocess.run(
                                [sys.executable, str(engine), choice]
                            )

                        if result.returncode == 0 and position in (2, 3) and login_theme:
                            print()
                            print("Optional Signal login theme")
                            ly_result = subprocess.run([
                                sys.executable,
                                str(src / "kokei/ly/apply.py")
                            ])

                            if ly_result.returncode != 0:
                                print("Signal theme not applied. Desktop deployment is unaffected.")

                        if result.returncode == 0:
                            print("\nOperation completed successfully.")
                        else:
                            print(f"\nOperation failed: {result.returncode}")

                        input("\nPress Enter to return...")

                    finally:
                        print("\033[?1049h\033[?25l", end="", flush=True)
                        last_screen = None

                    continue

                report_page()
                emit("This action is not connected yet.")
                emit("Press Enter to return.")

                while keypress() not in ("enter", "back", "q", "quit"):
                    pass

                continue

            report_page()
            header("kokei  /  simulation")

            steps = [
                "Check dependencies",
                "Validate configuration",
                "Prepare Kōkei components",
                "Prepare Studio",
                "Register session",
            ]

            if position == 0:
                steps = ["Check system", "Check source files"]
            elif position == 5:
                steps = ["Check ownership", "Archive installation"]
            elif login_theme:
                steps.append("Prepare Signal login theme")

            for i, step in enumerate(steps, 1):
                progress(i, len(steps), step)

            emit()
            emit("Simulation complete. No changes made.")
            emit("Enter to return")

            while keypress() not in (
                "enter", "back", "q", "quit"
            ):
                pass

    finally:
        globals()["colors"] = original_colors
        last_screen = None
        print("\033[?25h\033[?1049l", end="", flush=True)

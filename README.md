# pomo

A terminal Pomodoro timer written in Swift.

## Features

- Customizable work/break durations
- Multiple work cycles with break intervals
- Long break command for extended rest periods
- Session statistics and historical tracking
- Runs inside [herdr](https://github.com/ogilvieherdr/herdr) with notification support
- Falls back to terminal bell when not in herdr
- ANSI-colored countdown display
- Custom notification sound (MP3, WAV, AAC, FLAC, and more)
- Pause/resume timer with 'p' key
- Persistent configuration in ~/.config/pomo/config.json

![Pomodoro timer](Resources/timer.png)

## Usage

```bash
# Default 25-minute work session
pomo

# Custom duration (minutes)
pomo -d 15

# Multiple work cycles with breaks
pomo -c 3 -b 3

# Custom notification sound (any afplay-supported format)
pomo -s /path/to/chime.wav

# Multiple cycles with custom sound
pomo -c 3 -s ~/Sounds/pomo.mp3

# Pause/resume: press 'p' during any segment
# Skip to next segment: press 'c' during any segment

# Long break (10 minutes by default)
pomo break

# Custom duration long break
pomo break -d 15

# View statistics
pomo stats
pomo stats --week
pomo stats --month
pomo stats --year

# Log completed sessions manually
pomo log -m 45                    # Log 45 minutes of work
pomo log -h 2                     # Log 2 hours of work
pomo log -m 30 -t "10am"          # Log with custom start time
pomo log -m 15 --break            # Log a 15-minute break
pomo log -h 1 -t "14:00"          # Log hours with 24h start time
```

## Timer Controls

- **p / P** — Pause or resume the timer
- **c / C** — Skip to the next segment (or completion)

When paused, the timer shows a "PAUSED" indicator and the remaining time freezes. Press 'p' again to resume.

## Statistics

Track your Pomodoro usage over time. Sessions are automatically recorded and can be reviewed:

```bash
# Today's stats (default)
pomo stats

# This week
pomo stats --week

# This month
pomo stats --month

# This year
pomo stats --year
```

### Sample Output

```
📊 Pomodoro Stats - today
==================================================

📈 Work Sessions
--------------------------------------------------
  Sessions: 4
  Completed naturally: 3
  Total planned: 1h 40m
  Total actual: 1h 40m

☕ Breaks
--------------------------------------------------
  Breaks taken: 3
  Skipped: 1
  Total duration: 15m
  Average duration: 5m

📊 Summary
--------------------------------------------------
  Total time spent: 1h 55m
  Focus time: 1h 40m
```

Note: in the real terminal output, the title/separator, "Work Sessions", "Breaks" and "Summary" headings are ANSI-colored, and an overflow line (`Overflow: +Xm`) appears when actual time exceeds planned time. The sample above shows the text without color codes.

## Log Completed Sessions

Manually log work time or breaks that weren't tracked with the timer:

```bash
# Log 45 minutes of work
pomo log -m 45

# Log 2 hours of work
pomo log -h 2

# Log 30 minutes of work with a custom start time (12-hour or 24-hour format)
pomo log -m 30 -t "10am"
pomo log -m 30 -t "14:00"

# Log a 15-minute break
pomo log -m 15 --break
```

Logged sessions appear in statistics alongside timer sessions.

## Session Storage

Completed sessions are stored in `~/.config/pomo/sessions.json`. Each session record includes:

- Start and end timestamps
- Planned vs. actual duration
- Session type (work or break)
- Source (timer or manual)
- Completion status (completed, skipped, or interrupted)

## Configuration

Persistent settings are stored in `~/.config/pomo/config.json`:

```json
{
  "duration": 25,
  "cycles": 1,
  "breakDuration": 5,
  "sound": "/path/to/chime.wav"
}
```

CLI flags override persisted values, which override built-in defaults.

Supports any format playable by afplay: MP3, WAV, AAC, FLAC, AIFF, CAF, OGG, MIDI, and more.

## Building

```bash
swift build -c release
```

## Testing

```bash
swift test
```

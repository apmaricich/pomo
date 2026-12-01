import Foundation

enum ParseError: Error, CustomStringConvertible {
    case unknownFlag(String)
    case missingValue(String)
    case invalidValue(String, String)

    var description: String {
        switch self {
        case .unknownFlag(let flag):
            return "Unknown flag: \(flag)"
        case .missingValue(let flag):
            return "Flag \(flag) requires a value"
        case .invalidValue(let flag, let reason):
            return "Invalid value for \(flag): \(reason)"
        }
    }
}

// MARK: - CLI overrides

/// Overrides provided via command-line arguments; nil means "not specified."
struct CLIOverrides {
    let duration: Int?
    let cycles: Int?
    let breakDuration: Int?
    let sound: String?
}

// MARK: - CLI parsing and resolution

/// Maximum sane values for CLI durations/cycle counts (in minutes/cycles).
private let maxDurationMinutes = 24 * 60
private let maxCycles = 50

/// Validate a parsed positive integer against its upper bound.
private func validateBound(_ value: Int, flag: String, max: Int, unit: String) throws -> Int {
    guard value <= max else {
        throw ParseError.invalidValue(flag, "must be at most \(max) \(unit)")
    }
    return value
}

private func parsePositiveInt(_ argv: [String], index: inout Int, flag: String) throws -> Int {
    index += 1
    guard index < argv.count else {
        throw ParseError.missingValue(flag)
    }
    guard let value = Int(argv[index]) else {
        throw ParseError.invalidValue(flag, "must be a number")
    }
    guard value > 0 else {
        throw ParseError.invalidValue(flag, "must be positive")
    }
    return value
}

/// Expand a leading "~" or "~/" to the user's home directory.
private func expandTilde(_ path: String) -> String {
    guard path == "~" || path.hasPrefix("~/") else { return path }
    let home = ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()
    if path == "~" { return home }
    return home + String(path.dropFirst(1))
}

/// Validate the --sound path: non-empty after tilde expansion and existing on disk.
private func validateSoundPath(_ sound: String, flag: String) throws -> String {
    guard !sound.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw ParseError.invalidValue(flag, "must not be empty")
    }
    let expanded = expandTilde(sound)
    guard FileManager.default.fileExists(atPath: expanded) else {
        throw ParseError.invalidValue(flag, "file not found: \(sound)")
    }
    return expanded
}

func printUsage() {
    print("""
    Usage: pomo [COMMAND] [OPTIONS]

    A terminal pomodoro timer.

    Commands:
      log [FLAGS]                 Log a session manually
      stats [--day|--week|--month|--year]
                                  Show session statistics (default: today)
      break [-d <minutes>]        Long break (default: 10 minutes)

    log flags:
      -m, --minutes <count>       Minutes of work to log
      -h, --hours <count>         Hours of work to log
      -t, --start <time>          Start time (e.g. "10am", "14:00", "yesterday")
      --break                     Log a break instead of work

    Examples:
      pomo                        25-minute work session
      pomo -c 3 -b 3              3 cycles with 3-minute breaks
      pomo break                  10-minute long break
      pomo stats --week           This week's statistics
      pomo log -m 45              Log 45 minutes of work
      pomo log -h 2               Log 2 hours of work
      pomo log -m 30 -t "10am"    Log with a custom start time
      pomo log -m 15 --break      Log a 15-minute break

    Options:
      -d, --duration <minutes>    Work session duration (default: 25, max: 1440)
      -c, --cycles <count>        Number of work/break cycles (default: 1, max: 50)
      -b, --break <minutes>       Break duration between cycles (default: 5, max: 1440)
      -s, --sound <path>          Path to sound file for notifications (must exist)
      -h, --help                  Show this help message

    Configuration is stored in ~/.config/pomo/config.json. CLI flags
    override persisted values, which override built-in defaults.
    """)
}

/// Parse command-line arguments into CLIOverrides (nil = not specified).
/// Exits with usage on --help; throws ParseError on invalid input.
func parseOverrides(_ argv: [String]) throws -> CLIOverrides {
    var duration: Int?
    var cycles: Int?
    var breakDuration: Int?
    var sound: String?

    var index = 1
    while index < argv.count {
        let arg = argv[index]

        switch arg {
        case "-h", "--help":
            printUsage()
            exit(0)

        case "-d", "--duration":
            duration = try validateBound(try parsePositiveInt(argv, index: &index, flag: arg), flag: arg, max: maxDurationMinutes, unit: "minutes")

        case "-c", "--cycles":
            cycles = try validateBound(try parsePositiveInt(argv, index: &index, flag: arg), flag: arg, max: maxCycles, unit: "cycles")

        case "-b", "--break":
            breakDuration = try validateBound(try parsePositiveInt(argv, index: &index, flag: arg), flag: arg, max: maxDurationMinutes, unit: "minutes")

        case "-s", "--sound":
            index += 1
            guard index < argv.count else {
                throw ParseError.missingValue(arg)
            }
            sound = try validateSoundPath(argv[index], flag: arg)

        default:
            throw ParseError.unknownFlag(arg)
        }

        index += 1
    }

    return CLIOverrides(duration: duration, cycles: cycles, breakDuration: breakDuration, sound: sound)
}

/// Resolve final configuration: CLI overrides > persisted config > built-in defaults.
func resolveConfig(_ overrides: CLIOverrides) -> Config {
    let persisted = loadConfig()

    return Config(
        duration: overrides.duration ?? persisted.duration,
        cycles: overrides.cycles ?? persisted.cycles,
        breakDuration: overrides.breakDuration ?? persisted.breakDuration,
        sound: overrides.sound ?? persisted.sound
    )
}

import XCTest
@testable import pomo

final class ParseArgumentsTests: XCTestCase {

    private func makeTempSoundFile() throws -> String {
        let path = NSTemporaryDirectory() + "pomo-test-\(UUID().uuidString).mp3"
        FileManager.default.createFile(atPath: path, contents: Data("test".utf8))
        return path
    }

    private func cleanupTempFile(_ path: String) {
        try? FileManager.default.removeItem(atPath: path)
    }

    func testDefaultConfig() throws {
        let overrides = try parseOverrides(["pomo"])
        let config = resolveConfig(overrides)
        XCTAssertEqual(config.duration, 25)
        XCTAssertEqual(config.cycles, 1)
        XCTAssertEqual(config.breakDuration, 5)
    }

    func testCustomDuration() throws {
        let overrides = try parseOverrides(["pomo", "-d", "15"])
        let config = resolveConfig(overrides)
        XCTAssertEqual(config.duration, 15)
    }

    func testCustomCycles() throws {
        let overrides = try parseOverrides(["pomo", "-c", "3"])
        let config = resolveConfig(overrides)
        XCTAssertEqual(config.cycles, 3)
    }

    func testCustomBreakDuration() throws {
        let overrides = try parseOverrides(["pomo", "-b", "10"])
        let config = resolveConfig(overrides)
        XCTAssertEqual(config.breakDuration, 10)
    }

    func testAllCustomOptions() throws {
        let overrides = try parseOverrides(["pomo", "-d", "20", "-c", "2", "-b", "3"])
        let config = resolveConfig(overrides)
        XCTAssertEqual(config.duration, 20)
        XCTAssertEqual(config.cycles, 2)
        XCTAssertEqual(config.breakDuration, 3)
    }

    func testLongFormFlags() throws {
        let overrides = try parseOverrides(["pomo", "--duration", "30", "--cycles", "4", "--break", "8"])
        let config = resolveConfig(overrides)
        XCTAssertEqual(config.duration, 30)
        XCTAssertEqual(config.cycles, 4)
        XCTAssertEqual(config.breakDuration, 8)
    }

    func testUnknownFlag() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-z", "5"])) { error in
            if let parseError = error as? ParseError {
                if case .unknownFlag(let flag) = parseError {
                    XCTAssertEqual(flag, "-z")
                } else {
                    XCTFail("Expected .unknownFlag, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testMissingValue() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-d"])) { error in
            if let parseError = error as? ParseError {
                if case .missingValue(let flag) = parseError {
                    XCTAssertEqual(flag, "-d")
                } else {
                    XCTFail("Expected .missingValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testInvalidValue_notANumber() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-d", "abc"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-d")
                    XCTAssertEqual(reason, "must be a number")
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testInvalidValue_zero() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-d", "0"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-d")
                    XCTAssertEqual(reason, "must be positive")
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testInvalidValue_negative() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-c", "-2"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-c")
                    XCTAssertEqual(reason, "must be positive")
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    // MARK: - Sound validation

    func testMissingSoundFile_throws() {
        let missing = "/nonexistent/path/to/sound.mp3"
        XCTAssertThrowsError(try parseOverrides(["pomo", "-s", missing])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-s")
                    XCTAssertTrue(reason.contains("file not found"))
                    XCTAssertTrue(reason.contains(missing))
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testEmptySound_throws() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-s", ""])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-s")
                    XCTAssertEqual(reason, "must not be empty")
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testBlankSound_throws() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-s", "   "])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, _) = parseError {
                    XCTAssertEqual(flag, "-s")
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testSound_existingTempFile_succeeds() throws {
        let path = try makeTempSoundFile()
        defer { cleanupTempFile(path) }

        let overrides = try parseOverrides(["pomo", "-s", path])
        XCTAssertEqual(overrides.sound, path)
    }

    // MARK: - Tilde expansion

    func testSound_tildeExpansion_succeeds() throws {
        let tempHome = NSTemporaryDirectory() + "pomo-test-\(UUID().uuidString)"
        try FileManager.default.createDirectory(atPath: tempHome, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: tempHome) }
        let soundURL = URL(fileURLWithPath: tempHome).appendingPathComponent("chime.wav")
        try Data("test".utf8).write(to: soundURL)

        let oldHome = ProcessInfo.processInfo.environment["HOME"]
        setenv("HOME", tempHome, 1)
        defer {
            if let oldHome { setenv("HOME", oldHome, 1) } else { unsetenv("HOME") }
        }

        let overrides = try parseOverrides(["pomo", "-s", "~/chime.wav"])
        XCTAssertEqual(overrides.sound, soundURL.path)
    }

    func testSound_tildeExpansion_missingFile_throws() {
        let tempHome = NSTemporaryDirectory() + "pomo-test-\(UUID().uuidString)"
        try? FileManager.default.createDirectory(atPath: tempHome, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: tempHome) }

        let oldHome = ProcessInfo.processInfo.environment["HOME"]
        setenv("HOME", tempHome, 1)
        defer {
            if let oldHome { setenv("HOME", oldHome, 1) } else { unsetenv("HOME") }
        }

        XCTAssertThrowsError(try parseOverrides(["pomo", "-s", "~/definitely-missing.wav"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-s")
                    XCTAssertTrue(reason.contains("file not found"))
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    // MARK: - detectSubcommand regression

    func testDetectSubcommand_log_stripsLogAndReturnsCleanArgs() {
        let (subcommand, subArgs) = detectSubcommand(["pomo", "log", "-m", "30"])
        if case .log = subcommand {
            // expected
        } else {
            XCTFail("Expected .log subcommand")
        }
        XCTAssertEqual(subArgs, ["-m", "30"])
    }

    // MARK: - Bounds validation

    func testOversizedDuration_throws() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-d", "1441"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-d")
                    XCTAssertTrue(reason.contains("at most"))
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testOversizedBreakDuration_throws() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-b", "1441"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, _) = parseError {
                    XCTAssertEqual(flag, "-b")
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testOversizedCycles_throws() {
        XCTAssertThrowsError(try parseOverrides(["pomo", "-c", "51"])) { error in
            if let parseError = error as? ParseError {
                if case .invalidValue(let flag, let reason) = parseError {
                    XCTAssertEqual(flag, "-c")
                    XCTAssertTrue(reason.contains("at most"))
                } else {
                    XCTFail("Expected .invalidValue, got \(parseError)")
                }
            } else {
                XCTFail("Expected ParseError, got \(error)")
            }
        }
    }

    func testDurationOne_succeeds() throws {
        let overrides = try parseOverrides(["pomo", "-d", "1"])
        XCTAssertEqual(overrides.duration, 1)
    }

    func testDurationMax_succeeds() throws {
        let overrides = try parseOverrides(["pomo", "-d", "1440"])
        XCTAssertEqual(overrides.duration, 1440)
    }

    func testCyclesMax_succeeds() throws {
        let overrides = try parseOverrides(["pomo", "-c", "50"])
        XCTAssertEqual(overrides.cycles, 50)
    }

}

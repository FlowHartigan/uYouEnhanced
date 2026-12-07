# iPhone simulator playback gate

Workflow: **DumsTube Simulator Playback**, manually dispatchable, or triggered
by updates to this draft branch and relevant pull requests. It uses a generated
seven-second H.264/AAC MP4. No YouTube video, sign-in, device data, or DumsTube
IPA is needed or built.

On a Mac with Xcode, an iPhone simulator runtime, ffmpeg and XcodeGen:

```sh
bash Tests/SimulatorHarness/run.sh "$PWD/simulator-results"
```

The fixture app compiles the repository's actual SQLite repair and local
media validation. XCTest taps **All**, opens an entry, and waits for AVPlayer
to report a video presentation size and advance playback. It then verifies
a byte-identical exported copy with both playable tracks. A control without
the repair, a missing file, and a corrupt file must show an error without
closing the test app. The run saves the Xcode log and .xcresult bundle.

The harness exercises the recorded uYou metadata convention with a native
AVPlayer, not the proprietary uYou/YouTube UI or SideStore package. A passing
run is a prerequisite for handing off another IPA, not proof that the original
on-device crash is fixed. The system Files share destination and the exact
crash from the installed app still require a real iPhone; obtain its .ips
report and add a focused regression when the stack trace identifies a cause.

The artwork regression feeds the shared fallback into the same MediaPlayer legacy
artwork initializer with absent and present thumbnails, and checks that playback
still advances. The hook into uYou's real metadata code is not loaded in this app.

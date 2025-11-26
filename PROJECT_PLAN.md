# OSCBridge Project Plan

## Executive Summary

OSCBridge is a native macOS application that bridges PreSonus Faderport 8 control surfaces to RME TotalMix FX via OSC (Open Sound Control). The application will provide rich, interactive control of TotalMix mixing functions through the physical control surface, with motorised fader feedback and customisable profile mappings.

**Goal**: Create a proof of concept demonstrating bidirectional control between Faderport 8 and TotalMix FX.

---

## Research Findings Summary

### macOS Swift Development Stack (2025)

**Primary Framework**: SwiftUI
- Rapid development with declarative syntax
- Live preview functionality for iterative design
- Modern, actively maintained by Apple
- Best practice for new macOS apps in 2025

**Architecture**: MVVM with @Observable Macro
- Model-View-ViewModel separation
- @Observable macro (Swift 5.9+, macOS 14+) for reactive state management
- Better than older ObservableObject + Combine approach
- Excellent testability

**Development Tools**:
- Xcode 16+ (latest version with Swift 6)
- Swift Package Manager for dependencies
- XCTest for unit testing

### OSC Communication

**Recommended Library**: **OSCKit**
- GitHub: https://github.com/orchetect/OSCKit
- Version: 2.0.0 (October 2025, actively maintained)
- Swift 6 strict concurrency compliance
- Type-safe message handling
- Complete documentation
- SPM compatible

**Alternative**: SwiftOSC (stable but not actively maintained since 2020)

### MIDI Communication

**Recommended Library**: **MIDIKit**
- GitHub: https://github.com/orchetect/MIDIKit
- Modern Swift CoreMIDI wrapper
- MIDI 1.0 and 2.0 support
- Control surface protocol support (HUI, etc.)
- SPM compatible
- macOS 10.13+ support

**Alternative**: CoreMIDI (Apple's native framework, lower-level C API)

### RME TotalMix FX OSC Capabilities

**Port Configuration**:
- Incoming OSC: UDP port 7001 (TotalMix listens)
- Outgoing OSC: UDP port 9001 (TotalMix sends feedback)

**Supported Commands**: 100+ commands across 3 pages

**Page 1 (/1/)** - Basic Mixing:
- Volume faders (`/1/volume1` through `/1/volume24+`)
- Mute controls (`/1/mute/1/1`)
- Solo controls (`/1/solo/1/1`)
- Pan controls (`/1/pan1`)
- Bus selection (`/1/busInput`, `/1/busPlayback`, `/1/busOutput`)
- Master volume (`/1/masterVolume`)

**Page 2 (/2/)** - Track Navigation & Effects:
- Track navigation (`/2/track+`, `/2/track-`)
- Current track volume (`/2/volume`)
- EQ controls (`/2/eqEnable`, `/2/eqLowGain`, `/2/eqMidGain`, `/2/eqHighGain`)
- Compressor (`/2/compressorEnable`, `/2/compressorThreshold`)
- Gate (`/2/gateEnable`, `/2/gateThreshold`)

**Page 3 (/3/)** - Snapshots & Groups:
- Snapshot recall (`/3/snapshots/1/1` through `/3/snapshots/8/1`)
- Mute groups (`/3/muteGroups/1/1`)

**Global Commands**:
- Submix selection (`/setSubmix 0`)
- Bank configuration (`setBankStart`, `setOffsetInBank`)

**Value Format**:
- All values are floats from 0.0 to 1.0
- **CRITICAL**: Must be float type (0.5, not 0 or integer)
- Values map to dB, pan position, etc.

**Important Limitations**:
- No absolute addressing (must select bus first, then channel)
- Mute/solo are toggles (send 1.0 to toggle state)
- Effects only affect current track (requires navigation)
- 50-100ms delay recommended between command groups
- No direct monitor mute (use `mainDim` workaround)

**Official Resources**:
- OSC Command Reference: http://www.rme-audio.de/downloads/osc_table_totalmix_new.zip
- RME Forum: https://forum.rme-audio.de/

### PreSonus Faderport 8 Capabilities

**Physical Controls**:
- 8 motorised touch-sensitive faders (100mm long-throw)
  - 10-bit resolution in native mode (1,024 steps)
  - Dual-servo motorised system
- 8 scribble strip displays (above each fader)
- 57 backlit buttons with RGB colour support
- 1 rotary encoder with pushbutton (Pan/Param)
- Transport controls

**Communication Protocols**:
- **Native Mode** (Studio One): Full features, proprietary SysEx
- **HUI Mode**: Pro Tools compatibility
- **MCU Mode**: Mackie Control Universal (Logic, Cubase)
- **MIDI Mode**: Simplified MIDI CC (switchable on-the-fly, firmware v3.42+)

**Connectivity**:
- USB 2.0 (no separate drivers needed for basic MIDI)
- Appears as standard CoreMIDI device on macOS 10.11+

**MIDI Protocol Details**:
- Manufacturer ID: `00 01 06` (PreSonus)
- Device ID: `F0 00 01 06 02` (FaderPort 16/8)
- Pitch Bend messages: Fader positions (10-bit)
- Note On/Polypressure: Button presses
- Control Change: Parameters in MIDI mode
- SysEx: Motorised fader feedback, scribble strip updates, LED control

**Feedback Capabilities**:
- Motorised faders reflect DAW state
- LED indicators (57 buttons with individual control)
- Scribble strips display track names, levels, automation modes
- RGB colour coding for channels

**Reference Implementation**:
- Ardour DAW open-source implementation: https://github.com/Ardour/ardour/blob/master/libs/surfaces/faderport/faderport.cc

---

## System Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         OSCBridge App                            │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │                    SwiftUI Interface                       │  │
│  │  - Configuration UI                                        │  │
│  │  - Status monitoring                                       │  │
│  │  - Profile selection                                       │  │
│  └────────────────────┬───────────────────────────────────────┘  │
│                       │                                          │
│  ┌────────────────────▼───────────────────────────────────────┐  │
│  │           MVVM Layer (@Observable Models)                  │  │
│  │  - DeviceState                                             │  │
│  │  - MixerState                                              │  │
│  │  - ProfileConfiguration                                    │  │
│  └──────┬─────────────────────────────────────────┬───────────┘  │
│         │                                         │              │
│  ┌──────▼─────────────┐               ┌──────────▼───────────┐  │
│  │  MIDI Service      │               │   OSC Service        │  │
│  │  (MIDIKit)         │               │   (OSCKit)           │  │
│  │                    │               │                      │  │
│  │  - Device enum     │               │  - OSC client        │  │
│  │  - Input handling  │               │  - OSC server        │  │
│  │  - Output (SysEx)  │               │  - Message dispatch  │  │
│  │  - Fader feedback  │               │  - State tracking    │  │
│  └──────┬─────────────┘               └──────────┬───────────┘  │
│         │                                        │              │
│         │                 ┌──────────────────────▼────────────┐ │
│         │                 │   Mapping Engine                  │ │
│         └────────────────▶│  - Profile interpreter            │ │
│                           │  - Bidirectional mapping          │ │
│                           │  - Value conversion (MIDI↔OSC)    │ │
│                           └───────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
           │                                        │
           ▼                                        ▼
  ┌─────────────────────┐              ┌────────────────────────┐
  │  Faderport 8        │              │  RME TotalMix FX       │
  │  (USB MIDI)         │              │  (OSC UDP 7001/9001)   │
  └─────────────────────┘              └────────────────────────┘
```

### Core Components

#### 1. MIDI Service (MIDIKit Integration)
**Responsibilities**:
- Enumerate and detect Faderport 8 device
- Handle incoming MIDI messages (faders, buttons, encoder)
- Send outgoing MIDI messages (motorised fader positions, LED states, scribble strips)
- Parse pitch bend for fader values (10-bit resolution)
- Parse Note On/Polypressure for button presses
- Generate SysEx messages for feedback

**Key Classes**:
- `MIDIDeviceManager`: Device enumeration and connection
- `FaderportController`: Faderport-specific protocol handling
- `MIDIMessageParser`: Parse incoming MIDI to events
- `MIDIMessageGenerator`: Generate outgoing MIDI/SysEx

#### 2. OSC Service (OSCKit Integration)
**Responsibilities**:
- OSC client for sending commands to TotalMix (port 7001)
- OSC server for receiving feedback from TotalMix (port 9001)
- Message construction with proper float formatting
- State tracking for toggle commands (mute, solo, effects)
- Bus selection management
- Command queuing with timing delays
- **Multi-controller support** for absolute submix addressing (see below)

**Key Classes**:
- `OSCClientManager`: Send commands to TotalMix
- `OSCServerManager`: Receive feedback from TotalMix
- `TotalMixStateTracker`: Track current TotalMix state
- `OSCMessageQueue`: Queue messages with timing
- `MultiControllerManager`: Manage multiple OSC controllers for submix-locked addressing

**Multi-Controller Mode** (Optional Enhancement):
TotalMix supports up to 4 independent OSC controllers, each lockable to a specific submix:
- Controller 1: Port 7001 → Main Out submix
- Controller 2: Port 7002 → Headphones submix
- Controller 3: Port 7003 → ADAT 1/2 submix
- Controller 4: Port 7004 → Additional submix

This enables "absolute addressing" where commands to a specific port always affect the same submix, eliminating the need for `/setSubmix` commands. See `MULTI_CONTROLLER_RESEARCH.md` for details.

#### 3. Mapping Engine
**Responsibilities**:
- Interpret profile configurations
- Bidirectional mapping: MIDI events ↔ OSC commands
- Value conversion (MIDI 0-16383 ↔ OSC 0.0-1.0)
- Context management (which bus, which channel bank)
- Profile switching

**Key Classes**:
- `ProfileManager`: Load, save, switch profiles
- `MappingEngine`: Execute bidirectional mappings
- `ValueConverter`: Convert between MIDI and OSC ranges
- `ContextManager`: Track current bank, bus, channel offsets

#### 4. State Management (@Observable Models)
**Models**:
- `DeviceState`: Faderport connection state, MIDI device info
- `MixerState`: TotalMix channel states (volumes, mutes, pans, bus selection)
- `ProfileConfiguration`: Current profile settings, mappings
- `AppConfiguration`: OSC/MIDI port config, preferences

#### 5. SwiftUI Interface
**Views**:
- `MainView`: Primary app window
- `ConfigurationView`: OSC/MIDI port settings
- `ProfileEditorView`: Create/edit control profiles
- `StatusView`: Real-time connection status, MIDI/OSC activity
- `MappingView`: Visual representation of current mappings

---

## Proof of Concept Phases

### Phase 1: Project Setup & Dependencies
**Goal**: Set up Xcode project with all dependencies

**Tasks**:
1. Create new macOS app project in Xcode (SwiftUI, Swift 6)
2. Add Swift Package Manager dependencies:
   - OSCKit: https://github.com/orchetect/OSCKit
   - MIDIKit: https://github.com/orchetect/MIDIKit
3. Configure project structure (MVVM folders)
4. Set up Git repository (if not already)

**Success Criteria**:
- Project builds successfully
- Both libraries imported and accessible
- Basic SwiftUI window displays

**Estimated Time**: 30-60 minutes

---

### Phase 2: MIDI Detection & Input Display
**Goal**: Detect Faderport 8 and display incoming MIDI messages

**Tasks**:
1. Create `MIDIDeviceManager` class using MIDIKit
2. Enumerate MIDI devices and find Faderport 8
3. Set up MIDI input callback handler
4. Create simple SwiftUI view to display:
   - Device connection status
   - Raw MIDI messages (in real-time)
   - Fader values (parsed from pitch bend)
   - Button presses (parsed from Note On)
5. Test with physical Faderport 8

**Success Criteria**:
- App detects Faderport 8 when connected
- Moving faders displays pitch bend values
- Button presses display note numbers
- UI updates in real-time

**Estimated Time**: 2-3 hours

**Code Example Outline**:
```swift
import MIDIKit

class MIDIDeviceManager: ObservableObject {
    @Published var connectedDevice: String?
    @Published var lastMessage: String = ""

    private let midiManager = MIDIManager()

    func setup() {
        // Enumerate devices
        // Find "PreSonus FaderPort 8"
        // Set up input callback
    }

    func handleMIDIMessage(_ message: MIDIEvent) {
        switch message {
        case .pitchBend(let value):
            // Fader movement (0-16383)
        case .noteOn(let note, let velocity):
            // Button press
        default:
            break
        }
    }
}
```

---

### Phase 3: OSC Basic Communication
**Goal**: Send basic OSC commands to TotalMix and receive feedback

**Tasks**:
1. Create `OSCClientManager` using OSCKit
2. Create `OSCServerManager` to listen on port 9001
3. Implement basic commands:
   - `/1/busInput 1.0` (select input bus)
   - `/1/volume1 0.5` (set channel 1 to 50%)
   - `/1/masterVolume 0.8` (set master to 80%)
4. Create SwiftUI test interface with:
   - Text fields for OSC address
   - Slider for float value (0.0-1.0)
   - Send button
   - Feedback message display
5. Test with TotalMix FX running

**Success Criteria**:
- App sends OSC messages to TotalMix on port 7001
- TotalMix responds visually (bus selection, volume changes)
- App receives feedback on port 9001
- UI displays sent/received messages

**Estimated Time**: 2-3 hours

**Code Example Outline**:
```swift
import OSCKit

class OSCClientManager: ObservableObject {
    @Published var lastSent: String = ""
    @Published var lastReceived: String = ""

    private var client: OSCClient?
    private var server: OSCServer?

    func setup() {
        // Create client targeting localhost:7001
        // Create server listening on 9001
    }

    func sendCommand(_ address: String, value: Float) {
        let message = OSCMessage(address, values: [value])
        client?.send(message)
        lastSent = "\(address) \(value)"
    }

    func handleOSCMessage(_ message: OSCMessage) {
        // Parse feedback from TotalMix
        lastReceived = message.addressPattern
    }
}
```

---

### Phase 4: Bidirectional Control (Faderport → TotalMix)
**Goal**: Control TotalMix volumes with Faderport faders

**Tasks**:
1. Create `ValueConverter` utility:
   - Convert MIDI pitch bend (0-16383) → OSC float (0.0-1.0)
   - Apply logarithmic scaling for volume (dB conversion)
2. Create `MappingEngine` class:
   - Map Faderport fader 1-8 → TotalMix channels 1-8
   - Map bus selection (buttons) → `/1/busInput`, `/1/busPlayback`
3. Implement simple profile:
   - Fader 1 → `/1/volume1`
   - Fader 2 → `/1/volume2`
   - etc.
4. Add debouncing for rapid fader movements
5. Test control flow: Move fader → See TotalMix volume change

**Success Criteria**:
- Moving Faderport fader 1 changes TotalMix channel 1 volume
- All 8 faders control respective channels
- Smooth, responsive control without flooding
- Values convert correctly (full range 0-100%)

**Estimated Time**: 3-4 hours

**Code Example Outline**:
```swift
class ValueConverter {
    // MIDI pitch bend: 0-16383 (14-bit)
    // OSC value: 0.0-1.0 (float)

    func midiToOSC(pitchBend: Int) -> Float {
        return Float(pitchBend) / 16383.0
    }

    func oscToMIDI(value: Float) -> Int {
        return Int(value * 16383.0)
    }

    // For volume, consider logarithmic scaling
    func linearToDecibel(_ linear: Float) -> Float {
        // Convert 0.0-1.0 to dB range
    }
}

class MappingEngine {
    let oscClient: OSCClientManager
    let valueConverter = ValueConverter()

    func handleFaderMove(fader: Int, pitchBend: Int) {
        let oscValue = valueConverter.midiToOSC(pitchBend: pitchBend)
        let address = "/1/volume\(fader)"
        oscClient.sendCommand(address, value: oscValue)
    }
}
```

---

### Phase 5: Motorised Fader Feedback (TotalMix → Faderport)
**Goal**: Update Faderport motorised faders when TotalMix state changes

**Tasks**:
1. Parse TotalMix feedback messages from port 9001:
   - `/1/volume1Val -12.1 dB` → Extract channel and dB value
2. Convert dB or normalised value → MIDI pitch bend (0-16383)
3. Send SysEx or pitch bend to Faderport to move motors
4. Implement state tracking to avoid feedback loops
5. Test: Change volume in TotalMix → Faderport fader moves automatically

**Success Criteria**:
- Changing volume in TotalMix GUI moves corresponding Faderport fader
- Faders move smoothly without jitter
- No feedback loops (control from either side works)
- State synchronisation on app launch

**Estimated Time**: 4-5 hours

**Challenges**:
- Faderport SysEx protocol for motorised faders (may need Ardour reference)
- Preventing feedback loops
- Handling multiple simultaneous changes

---

### Phase 6: Profile System Design
**Goal**: Create flexible profile system for different control mappings

**Tasks**:
1. Define `Profile` data structure:
   - Name
   - Fader mappings (which fader → which OSC address)
   - Button mappings (which button → which command)
   - Bus mode (Input/Playback/Output)
   - Bank offset (channels 1-8, 9-16, etc.)
2. Implement profile storage (JSON or property list)
3. Create SwiftUI profile selector
4. Implement at least 2 example profiles:
   - **"Input Channels"**: Control input bus channels 1-8
   - **"Playback Channels"**: Control playback bus channels 1-8
5. Add profile switching without app restart

**Success Criteria**:
- User can switch between profiles from UI
- Each profile maps controls differently
- Profiles persist between app launches
- Clean switching without state corruption

**Estimated Time**: 3-4 hours

**Profile Example (JSON)**:
```json
{
  "name": "Input Channels 1-8",
  "bus": "input",
  "bankOffset": 0,
  "faders": [
    {"fader": 1, "oscAddress": "/1/volume1"},
    {"fader": 2, "oscAddress": "/1/volume2"},
    // ...
  ],
  "buttons": [
    {"button": "mute1", "oscAddress": "/1/mute/1/1"},
    {"button": "solo1", "oscAddress": "/1/solo/1/1"}
    // ...
  ]
}
```

---

### Phase 7: Enhanced UI & Polish
**Goal**: Create polished, user-friendly interface

**Tasks**:
1. Design main window layout:
   - Top: Connection status (MIDI device, OSC connection)
   - Middle: Profile selector, current mappings display
   - Bottom: Real-time activity log
2. Add configuration panel:
   - OSC port settings (default 7001/9001)
   - MIDI device selection (if multiple devices)
   - Auto-connect options
3. Visual feedback:
   - LED indicators for connection status
   - Real-time fader position display
   - OSC message activity indicator
4. Error handling and user notifications:
   - "TotalMix not responding" alert
   - "Faderport disconnected" alert
   - Helpful setup instructions

**Success Criteria**:
- Professional, clean macOS UI
- Clear status indicators
- Easy configuration without technical knowledge
- Helpful error messages

**Estimated Time**: 4-6 hours

---

## Technical Considerations

### Performance

**MIDI Message Rate**:
- Faderport can generate 100+ messages/second during rapid fader movements
- Implement debouncing/throttling (10-20ms minimum)
- Use Swift async/await for non-blocking processing

**OSC Message Rate**:
- TotalMix can handle 100+ OSC messages/second
- Queue messages with 50-100ms delays for complex sequences
- Use OSC bundles when sending multiple simultaneous commands

**Memory Management**:
- SwiftUI + @Observable should handle reactivity efficiently
- Avoid retaining large MIDI/OSC message buffers
- Clear old log messages to prevent unbounded growth

### Concurrency

Use Swift 6 strict concurrency features:
- `@MainActor` for UI updates
- `actor` for shared state management (MIDI/OSC services)
- async/await for network operations
- Avoid data races with proper isolation

**Example**:
```swift
@MainActor
class DeviceState: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var lastActivity: String = ""
}

actor OSCClientManager {
    private var client: OSCClient?

    func sendCommand(_ address: String, value: Float) async {
        // Thread-safe OSC sending
    }
}
```

### Error Handling

**Common Scenarios**:
- TotalMix not running (OSC connection refused)
- Faderport not connected (MIDI device unavailable)
- OSC port already in use (another app using 7001/9001)
- Malformed OSC messages from TotalMix

**Strategy**:
- Graceful degradation (show warnings, allow manual reconnection)
- Auto-reconnect with exponential backoff
- Clear user notifications for each error type
- Logging for debugging (but not overwhelming)

### Testing Strategy

**Unit Tests**:
- `ValueConverter`: Test MIDI ↔ OSC conversions
- `MappingEngine`: Test profile interpretation
- `TotalMixStateTracker`: Test state updates

**Integration Tests**:
- Mock MIDI device sending test messages
- Mock OSC server responding to commands
- Test full mapping flow without physical hardware

**Manual Testing**:
- Test with actual Faderport 8 and TotalMix FX
- Test edge cases (rapid fader movements, button mashing)
- Test profile switching during active control
- Test connection/disconnection scenarios

---

## Known Limitations & Workarounds

### TotalMix Limitations

| Limitation | Impact | Workaround |
|-----------|--------|-----------|
| No absolute addressing | Must select bus before channel commands | **Multi-controller mode**: Configure up to 4 OSC controllers on different ports, each locked to a specific submix. See `MULTI_CONTROLLER_RESEARCH.md` |
| Toggle-only mute/solo | Can't set absolute state | Track state via feedback messages |
| Effects per-track only | 190+ commands to affect all tracks | Use mute groups or snapshots |
| No monitor mute OSC | Can't mute main monitor directly | Use `/1/mainDim` to maximum |

### Faderport Limitations

| Limitation | Impact | Workaround |
|-----------|--------|-----------|
| Only 8 faders | Can't control 24+ TotalMix channels simultaneously | Implement bank switching |
| Native mode requires SysEx | Complex protocol implementation | Start with MIDI mode, upgrade later |
| Scribble strips need SysEx | Can't show channel names initially | Phase 2 feature |

---

## Dependencies Summary

### Swift Packages (SPM)

```swift
// Package.swift dependencies
dependencies: [
    .package(url: "https://github.com/orchetect/OSCKit", from: "2.0.0"),
    .package(url: "https://github.com/orchetect/MIDIKit", from: "0.9.0")
]
```

### System Requirements

- macOS 14+ (for @Observable macro support)
- Xcode 16+ (for Swift 6)
- RME TotalMix FX (any recent version with OSC support)
- PreSonus Faderport 8 (USB connected)

### Optional Tools

- **oscsend** (command-line OSC testing): Install via `brew install liblo`
- **MIDI Monitor** (free macOS app): https://www.snoize.com/MIDIMonitor/
- **Protokol** (OSC monitor): https://hexler.net/protokol

---

## Proof of Concept Success Criteria

The proof of concept will be considered successful when:

1. ✅ App detects and connects to Faderport 8 automatically
2. ✅ App sends OSC commands to TotalMix FX and receives confirmation
3. ✅ Moving Faderport fader 1 changes TotalMix channel 1 volume in real-time
4. ✅ Changing TotalMix channel 1 volume in TotalMix GUI moves Faderport fader 1
5. ✅ All 8 faders work bidirectionally with smooth, responsive control
6. ✅ User can switch between at least 2 different profiles (Input vs Playback)
7. ✅ App provides clear status indicators and error messages
8. ✅ No crashes, memory leaks, or performance issues during normal operation

---

## Next Steps

1. Set up Xcode project and add dependencies (Phase 1)
2. Complete MIDI detection and display (Phase 2)
3. Complete OSC communication and bidirectional control (Phases 3-4)
4. Implement motorised feedback and profile system (Phases 5-6)
5. Polish UI and comprehensive testing (Phase 7)

---

## Resources & References

### Documentation
- [OSCKit Documentation](https://github.com/orchetect/OSCKit)
- [MIDIKit Documentation](https://github.com/orchetect/MIDIKit)
- [RME TotalMix OSC Command Table](http://www.rme-audio.de/downloads/osc_table_totalmix_new.zip)
- [Faderport 8 Manual](https://support.presonus.com/)
- [Apple CoreMIDI Documentation](https://developer.apple.com/documentation/coremidi/)

### Community
- [RME Forum OSC Discussions](https://forum.rme-audio.de/)
- [Ardour Faderport Implementation](https://github.com/Ardour/ardour/blob/master/libs/surfaces/faderport/)

### Tools
- MIDI Monitor: https://www.snoize.com/MIDIMonitor/
- Protokol (OSC): https://hexler.net/protokol
- oscsend: `brew install liblo`

---

## Project Structure

```
OSCBridge/
├── OSCBridge.xcodeproj
├── OSCBridge/
│   ├── App/
│   │   └── OSCBridgeApp.swift          # App entry point
│   ├── Models/
│   │   ├── DeviceState.swift           # @Observable model
│   │   ├── MixerState.swift            # @Observable model
│   │   ├── ProfileConfiguration.swift  # Profile data
│   │   └── AppConfiguration.swift      # Settings
│   ├── Services/
│   │   ├── MIDIDeviceManager.swift     # MIDIKit integration
│   │   ├── FaderportController.swift   # Faderport-specific
│   │   ├── OSCClientManager.swift      # OSCKit client
│   │   ├── OSCServerManager.swift      # OSCKit server
│   │   └── TotalMixStateTracker.swift  # State management
│   ├── Utilities/
│   │   ├── ValueConverter.swift        # MIDI ↔ OSC conversion
│   │   ├── MappingEngine.swift         # Profile execution
│   │   └── ContextManager.swift        # Bank/bus tracking
│   ├── Views/
│   │   ├── MainView.swift              # Primary window
│   │   ├── ConfigurationView.swift     # Settings panel
│   │   ├── ProfileEditorView.swift     # Profile management
│   │   ├── StatusView.swift            # Connection status
│   │   └── MappingView.swift           # Visual mappings
│   └── Resources/
│       ├── Assets.xcassets
│       └── Profiles/
│           ├── InputChannels.json
│           └── PlaybackChannels.json
├── OSCBridgeTests/
│   ├── ValueConverterTests.swift
│   ├── MappingEngineTests.swift
│   └── StateTrackerTests.swift
├── PROJECT_PLAN.md                     # This document
└── README.md                           # Project overview
```

---

## Conclusion

This project is highly achievable based on the research findings. Both RME TotalMix FX and PreSonus Faderport 8 have well-documented protocols, and excellent Swift libraries (OSCKit, MIDIKit) exist for communication. The proof of concept phases are incremental and testable, allowing for validation at each step.

The key technical challenges are:
1. Motorised fader feedback (SysEx protocol complexity)
2. State synchronisation and feedback loop prevention
3. Profile system design for flexibility

However, all challenges have known solutions from reference implementations (Ardour, TouchOSC templates, community examples).

**Recommendation**: Proceed with Phase 1 immediately. The project has strong technical foundation and clear path to success.

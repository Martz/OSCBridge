# OSCBridge

A native macOS application that bridges PreSonus Faderport 8 control surfaces to RME TotalMix FX via OSC (Open Sound Control).

## Overview

OSCBridge provides rich, interactive control of TotalMix mixing functions through the Faderport 8 physical control surface, with motorised fader feedback and customisable profile mappings.

## Features

- ✅ **Bidirectional control**: Faderport faders control TotalMix volumes
- ✅ **Motorised fader feedback**: TotalMix changes move Faderport faders
- ✅ **Mute/Solo buttons**: Toggle channel mute and solo states
- ✅ **Profile system**: Create, edit, duplicate, and delete control profiles
- ✅ **Bus support**: Input, Playback, and Output bus profiles
- ✅ **Bank support**: Control channels 1-8, 9-16, or 17-24
- ✅ **Activity logging**: Real-time MIDI and OSC message display with copy support
- ✅ **Interactive mixer view**: Draggable on-screen faders
- ✅ **Native SwiftUI interface**: Modern macOS design

## Technology Stack

- **Language**: Swift 6
- **UI Framework**: SwiftUI
- **Architecture**: MVVM with @Observable
- **Dependencies**:
  - [OSCKit](https://github.com/orchetect/OSCKit) - OSC communication
  - [MIDIKit](https://github.com/orchetect/MIDIKit) - MIDI communication

## Requirements

- macOS 14 or later
- RME TotalMix FX with OSC enabled
- PreSonus Faderport 8 (USB connected)
- Xcode 16+ (for development)

## Quick Start

### Enable OSC in TotalMix

1. Open TotalMix FX
2. Navigate to `Options` → `Enable OSC Control`
3. Go to `Options` → `Settings` → `OSC` tab
4. Configure:
   - Remote Controller 1: `In Use` ✓
   - Port incoming: `7001`
   - Port outgoing: `9001`

### Connect Faderport 8

1. Connect Faderport 8 via USB
2. Verify it appears in `Audio MIDI Setup` app
3. Launch OSCBridge (it will auto-detect the device)

## Project Structure

See [PROJECT_PLAN.md](PROJECT_PLAN.md) for detailed architecture and implementation plan.

```
OSCBridge/
├── OSCBridge/
│   ├── App/                 # App entry point
│   ├── Models/              # @Observable state models
│   ├── Services/            # MIDI and OSC services
│   ├── Utilities/           # Value conversion, mapping
│   ├── Views/               # SwiftUI interface
│   └── Resources/           # Assets and profiles
├── OSCBridgeTests/          # Unit tests
└── PROJECT_PLAN.md          # Detailed implementation plan
```

## Development Status

This project has completed its proof of concept phase:

- ✅ **Phase 1**: Project setup & dependencies
- ✅ **Phase 2**: MIDI detection & input handling
- ✅ **Phase 3**: OSC communication with TotalMix
- ✅ **Phase 4**: Bidirectional fader control
- ✅ **Phase 5**: Motorised fader feedback
- ✅ **Phase 6**: Profile system with CRUD operations
- ✅ **Phase 7**: Enhanced UI with activity logging

### Upcoming Features

- Bank switching via Faderport buttons
- Scribble strip display support (SysEx)
- Multi-controller OSC mode for absolute addressing


## Resources

### Official Documentation
- [RME TotalMix OSC Command Table](http://www.rme-audio.de/downloads/osc_table_totalmix_new.zip)
- [RME Forum](https://forum.rme-audio.de/)
- [Faderport 8 Manual](https://support.presonus.com/)

### Libraries
- [OSCKit Documentation](https://github.com/orchetect/OSCKit)
- [MIDIKit Documentation](https://github.com/orchetect/MIDIKit)

### Tools
- [MIDI Monitor](https://www.snoize.com/MIDIMonitor/) - Debug MIDI messages
- [Protokol](https://hexler.net/protokol) - Debug OSC messages
- oscsend - Command-line OSC testing (`brew install liblo`)

## Technical Details

### OSC Communication
- **Incoming**: UDP port 7001 (TotalMix listens)
- **Outgoing**: UDP port 9001 (TotalMix feedback)
- **Format**: OSC messages with float values (0.0-1.0)

### MIDI Communication
- **Protocol**: USB MIDI (CoreMIDI)
- **Device**: PreSonus Faderport 8
- **Modes**: Native, HUI, MCU, MIDI
- **Resolution**: 10-bit (1,024 steps) in native mode

### Key Mappings (Example Profile)

| Faderport | TotalMix OSC Address | Function |
|-----------|---------------------|----------|
| Fader 1-8 | `/1/volume1` - `/1/volume8` | Channel volumes |
| Mute 1-8 | `/1/mute/1/1` - `/1/mute/8/1` | Channel mutes |
| Solo 1-8 | `/1/solo/1/1` - `/1/solo/8/1` | Channel solos |
| Pan Encoder | `/1/pan1` - `/1/pan8` | Channel pan |

## Contributing

This is currently a proof of concept project. Contributions welcome once initial implementation is complete.

## Licence

TBD

## Author

Martin Palastanga

## Acknowledgements

- RME for TotalMix FX OSC support
- PreSonus for Faderport 8
- orchetect for OSCKit and MIDIKit libraries
- Ardour DAW for reference implementation

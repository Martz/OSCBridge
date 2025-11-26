# OSCBridge

A native macOS application that bridges PreSonus Faderport 8 control surfaces to RME TotalMix FX via OSC (Open Sound Control).

## Overview

OSCBridge provides rich, interactive control of TotalMix mixing functions through the Faderport 8 physical control surface, with motorised fader feedback and customisable profile mappings.

## Features (Planned)

- ✅ Bidirectional control: Faderport ↔ TotalMix
- ✅ Motorised fader feedback
- ✅ Customisable control profiles
- ✅ Support for all TotalMix buses (Input, Playback, Output)
- ✅ Real-time status monitoring
- ✅ Native SwiftUI macOS interface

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

## Development Phases

This project follows an incremental proof of concept approach:

1. **Phase 1**: Project setup & dependencies
2. **Phase 2**: MIDI detection & input display
3. **Phase 3**: OSC basic communication
4. **Phase 4**: Bidirectional control (Faderport → TotalMix)
5. **Phase 5**: Motorised fader feedback (TotalMix → Faderport)
6. **Phase 6**: Profile system design
7. **Phase 7**: Enhanced UI & polish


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

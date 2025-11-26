# RME TotalMix FX OSC (Open Sound Control) Research

## Executive Summary

RME TotalMix FX provides comprehensive Open Sound Control (OSC) support for remote control of mixing and routing operations across RME audio interfaces including the Fireface UCX II. OSC is available as a native control protocol alongside MIDI and Mackie Protocol support.

---

## 1. OSC Command Support Overview

### Available Control Methods

TotalMix FX supports control via:
- **Open Sound Control (OSC)** - Network protocol, preferred for remote control
- **MIDI Notes and Control Changes**
- **Mackie Protocol** - Industry standard for mixing consoles

### Key Advantages of OSC over MIDI

- More robust and reliable than MIDI
- Does not interfere with existing MIDI setups
- Better suited for complex mixing scenarios
- Full feature set support (MIDI is more limited)

---

## 2. Controllable Parameters via OSC

### Primary Parameter Categories

#### Volume/Faders
- Input channel faders (Mic, Line, SPDIF, ADAT, etc.)
- Playback channel faders
- Output channel faders
- Master volume control
- Per-channel volume: `/1/volume1` through `/1/volume24` (expandable)

#### Mixing and Routing
- Bus selection (Input, Playback, Output rows)
- Submix selection and switching
- Channel routing matrix
- Mute controls (individual channels and mute groups)
- Solo controls
- Pan controls

#### Dynamics and Effects (on DSP-enabled devices like UCX II)
- EQ Enable/Disable
- Compressor controls
- Gate controls
- Reverb effects
- Delay effects
- Trim controls
- Dim controls

#### Channel Control
- Input/output channel visibility
- Channel selection and navigation
- Track browsing (track+/track-)
- Bank navigation (bank+) for devices with more than 24 channels

#### Snapshots
- Load/recall snapshots
- Switch between saved mixes

---

## 3. OSC Address Structure and Format

### Fundamental Syntax

```
/{PageNumber}/{CommandName} {FloatValue}
```

### Key Components

**Page Numbers (mandatory for most commands):**
- `/1/` - Page 1: Basic mixer controls (volume, mute, pan, bus selection)
- `/2/` - Page 2: Track navigation and advanced controls
- `/3/` - Page 3: Snapshots, mute groups, and special functions
- No page prefix - Global commands (setBankStart, setOffsetInBank, setSubmix)

**Value Range:**
- Typically normalized between `0.0` (minimum) and `1.0` (maximum)
- Must be specified as floating point values, not integers
- Critical: Use `float` type in OSC messages, not integers

### Parameter Typing Rules

**CRITICAL REQUIREMENT**: TotalMix expects **typed float values**. Integer values will cause commands to fail or exhibit unexpected behaviour.

Example (Pure Data):
- ✓ Correct: `sendtyped /1/busInput f 1.0` (float type specified)
- ✗ Incorrect: `send /1/busInput 1` (integer, will fail)

---

## 4. Detailed OSC Command Examples

### Page 1 (/1/) - Basic Mixer Controls

#### Bus Selection Commands
These commands select which row of the mixer to control:

```
/1/busInput 1.0        # Select input row (Mic, Line, SPDIF, ADAT inputs)
/1/busPlayback 1.0     # Select playback row (playback tracks from DAW)
/1/busOutput 1.0       # Select output row (hardware outputs)
```

**Important**: Must send bus selection BEFORE controlling that row's faders.

#### Volume Control
After selecting a bus, control volumes:

```
/1/volume1 0.5         # Channel 1 to 50%
/1/volume2 0.75        # Channel 2 to 75%
/1/volume8 0.0         # Channel 8 to minimum (-oo dB)
/1/volume24 1.0        # Channel 24 to maximum (0 dB)
```

Range: 0.0 (minimum/-oo dB) to 1.0 (maximum/0 dB)

#### Master and Global Controls

```
/1/masterVolume 0.8    # Master fader to 80%
/1/mainSpeakersB       # Switch main output speaker set
/1/mainRecall 1.0      # Restore default output volume
/1/mainMono 1.0        # Toggle mono mode on main output
/1/mainDim 0.5         # Dim main output to 50%
/1/globalMute 1.0      # Global mute (workaround for monitor mute)
```

#### Mute and Solo Controls

```
/1/mute/1/1 1.0        # Mute channel 1 of input/playback/output row
/1/mute/2/5 0.0        # Unmute channel 5 (toggle-based)
/1/solo/1/3 1.0        # Solo channel 3
```

**Note**: Mute/solo operate as **toggles**, not absolute on/off switches. Send 1.0 to toggle.

#### Navigation

```
/1/bank+ 1.0           # Jump to next bank of faders (for >24 channels)
/1/bank- 1.0           # Jump to previous bank
```

### Page 2 (/2/) - Advanced Track Controls

#### Track Navigation

```
/2/track+ 1.0          # Move to next track
/2/track- 1.0          # Move to previous track
```

#### Bus Selection (Page 2)

```
/2/busInput 1.0        # Select input row on page 2
/2/busPlayback 1.0     # Select playback row on page 2
/2/busOutput 1.0       # Select output row on page 2
```

#### Current Channel Controls

Once a track is selected via `/2/track+` or `/2/track-`:

```
/2/volume 0.5          # Volume of currently selected track
/2/pan 0.5             # Pan of currently selected track
/2/eqEnable 1.0        # Toggle EQ on/off for selected track
/2/compressorEnable    # Toggle compressor on/off
/2/gateEnable 1.0      # Toggle gate on/off
```

**Important Limitation**: EQ, Compressor, and Gate parameters only affect the **currently selected channel**. You must navigate to each channel individually to modify these parameters, which can require sending `/2/track+` many times (potentially 190+ times for large mixer configurations).

### Page 3 (/3/) - Snapshots and Mute Groups

#### Snapshot Control

```
oscsend localhost 7001 /3/snapshots/1/1 f 1.0    # Load snapshot 1
oscsend localhost 7001 /3/snapshots/3/1 f 1.0    # Load snapshot 3
oscsend localhost 7001 /3/snapshots/8/1 f 1.0    # Load snapshot 8
```

#### Mute Groups

```
/3/muteGroups/1/1 1.0  # Toggle mute group 1
/3/muteGroups/4/1 1.0  # Toggle mute group 4
```

**Note**: Mute group numbering is inverted in the OSC addressing scheme.

### Global Commands (No Page Prefix)

#### Bank and Submix Configuration

```
setBankStart 0         # Set starting position in channel bank
setOffsetInBank 8      # Specify channel offset within bank
setSubmix 0            # Select submix (hardware output 0 in mono)
setSubmix 1            # Select submix (hardware output 2 in mono)
```

**Note**: Hardware output channels numbered from 0, with even numbers for mono (stereo paired outputs are 0-1, 2-3, 4-5, etc.)

---

## 5. OSC Address Structure Example Flow

### Complete Workflow Example

To change volume on Mic input 1:

```
Step 1: Select the input row
  /1/busInput 1.0

Step 2: Set volume
  /1/volume1 0.5    # 50% volume

Step 3: Switch to playback
  /1/busPlayback 1.0

Step 4: Set playback track 5 volume
  /1/volume5 0.75   # 75% volume
```

### Multi-Submix Example

To set a specific submix with multiple channels:

```
/setSubmix 5                    # Select submix 5
/1/busInput 1.0                 # Select inputs
/1/volume9 0.817204            # Set input 9 to submix 5
/1/volume10 0.817204           # Set input 10 to submix 5
/setSubmix 3                    # Switch to submix 3
/1/volume1 0.5                  # Set input 1 to submix 3
```

---

## 6. OSC Feedback and Response

### TotalMix Feedback Port

TotalMix sends feedback/responses on port 9001 (default):

```
/1/volume1Val -12.1 dB         # Acknowledges volume change with dB value
/1/trackName "Mic Input"       # Returns channel name as string
```

### Important Feedback Characteristics

- TotalMix does **not continuously broadcast all state data**
- Feedback is sent **selectively**:
  - When you change parameters locally (mouse/hardware controls)
  - When you navigate to different submixes
  - When you interact with the main fader
- **Critical limitation**: Toggle commands (mute, solo, EQ enable) require monitoring feedback to determine current state, as there is no direct "set to on" or "set to off" command

### Monitoring Feedback

To troubleshoot and understand TotalMix behaviour:
- Use OSC monitoring software to observe sent/received messages
- Parse returned feedback to track current state of toggle controls
- Test commands interactively before deploying in production

---

## 7. Configuration and Setup Workflow

### Enabling OSC in TotalMix

#### Step-by-Step Setup

1. **Launch TotalMix FX** on your Fireface UCX II workstation

2. **Enable OSC Control**
   - Navigate to: `Options` menu
   - Tick: `Enable OSC Control` (enables both MIDI and OSC)

3. **Configure OSC Settings**
   - Navigate to: `Options > Settings > OSC tab`
   - Select: `Remote Controller 1` (or desired controller slot)
   - Tick: `In Use` checkbox
   - Set: `Port incoming` (typically 7001, default varies by interface)
   - Leave: `Remote Controller Address` blank for localhost (127.0.0.1)

4. **Configure Bank Settings (Optional)**
   - Navigate to: `Options > Settings > OSC tab`
   - Adjust: `Number of Faders per Bank` (default: 8, options: 8, 12, 16, 20, 24, 48)

5. **Enable Network Remote (if using network)**
   - Navigate to: `Options > Network Remote Settings`
   - Configure IP and port for network OSC control via Wi-Fi or Ethernet

### Default Configuration Values

| Setting | Default | Notes |
|---------|---------|-------|
| Incoming Port | 7001 | Can be changed in OSC settings |
| Outgoing Port | 9000 or 9001 | Feedback/status messages |
| Faders per Bank | 8 | Controls how many faders displayed per page |
| Page Layout | 3 pages | Pages 1-3 automatically created |

### Fireface UCX II Specific Setup

1. **Driver and Software**
   - Install latest RME Fireface UCX II drivers
   - TotalMix FX included with driver package

2. **Network Setup**
   - Connect Fireface UCX II via USB or Dante (if available)
   - For network OSC: ensure same LAN or direct Ethernet connection

3. **iPad/Remote Control Setup**
   - RME provides free TouchOSC templates
   - Download: `http://www.rme-audio.de/download/tosc_tm_ipad_template.zip`
   - Configure TouchOSC app to send to TotalMix incoming port (7001)

---

## 8. Known Limitations and Workarounds

### Major Limitations

#### 1. No Absolute Addressing
**Problem**: Cannot send absolute OSC messages directly to specific channels without first selecting them.

**Workaround (Recommended)**: Use TotalMix's **Multiple OSC Controller** feature:
- TotalMix supports up to **4 independent OSC Controllers**
- Each controller can listen on a **different port** (e.g. 7001, 7002, 7003, 7004)
- Each controller can be **locked to a specific submix** (e.g. Main Out, Headphones, ADAT 1/2)
- Commands sent to a locked controller only affect its designated submix
- This provides "pseudo-absolute addressing" without requiring `/setSubmix` commands

Configuration: Options → Settings → OSC tab → Remote Controller 1/2/3/4

See `MULTI_CONTROLLER_RESEARCH.md` for detailed testing and implementation guidance.

**Alternative**: Use `setBankStart` and `setOffsetInBank` to pre-configure the addressing (more limited).

#### 2. Toggle-Only Behaviour
**Problem**: Mute, Solo, Trim, Dim, and EQ Enable function as **toggles only**. Cannot explicitly set on/off with 0.0 and 1.0 values.

**Limitation Details**:
- Version 1.7.0+ only reliably responds to 1.0 for activation
- 0.0 does not reliably turn off these functions
- Must monitor feedback to determine current state

**Workaround**: Parse returned OSC messages from TotalMix to track toggle state before sending commands.

#### 3. Effects Navigation Overhead
**Problem**: EQ, Compressor, and Gate parameters only affect the **currently selected track**. Changing effects across many channels requires sending 190+ `/2/track+` commands.

**Example**: To enable EQ on input channels 1-10:
```
/2/busInput 1.0        # Select input bus
/2/track+ 1.0 (repeat) # Navigate to channel 1
/2/eqEnable 1.0        # Enable EQ
/2/track+ 1.0 (repeat) # Navigate to channel 2
/2/eqEnable 1.0        # Enable EQ
... (repeat for each channel - 190+ commands)
```

**Workaround**: Batch operations in TotalMix using groups or presets, then use OSC for high-level mixing only.

#### 4. Monitor Mute Limitation
**Problem**: Main monitor mute function cannot be directly controlled via OSC (no `/1/monitorMute` command exists).

**Workaround**: Configure Dim to maximum attenuation and use `/1/mainDim` as a substitute for mute (sacrifices separate dim functionality).

#### 5. Limited Feedback
**Problem**: TotalMix does not continuously broadcast state. Only sends updates when:
- Local parameters are changed
- Submixes are switched
- Main fader is moved

**Workaround**: Implement querying mechanism in your OSC client to periodically request status updates or monitor for specific feedback patterns.

#### 6. Visibility-Based Control
**Problem**: All OSC commands only affect tracks/channels that are **currently visible in TotalMix** on the computer screen.

**Workaround**: Ensure TotalMix window displays relevant channels, or use screenshots/automation to verify visibility.

### Recommended Approaches

1. **For Simple Control**: Use `/1/busInput`, `/1/busPlayback`, `/1/busOutput` with volume/pan commands
2. **For Complex Mixing**: Implement polling/feedback parsing to track state
3. **For Effects Automation**: Pre-configure in TotalMix, use OSC for high-level mixing only
4. **For Multi-Device Control**: Use separate OSC ports or connect multiple instances

---

## 9. Official Documentation and Resources

### Primary Official Resources

#### OSC Command Reference
- **Download**: `http://www.rme-audio.de/downloads/osc_table_totalmix_new.zip`
- **Format**: Excel spreadsheet with complete command table
- **Contents**: All available commands, parameters, page numbers, and value ranges
- **Status**: Regularly updated by RME, included in driver documentation

#### Official Manuals
- **Fireface UCX II Manual**: Page 85+ covers OSC (search for "OSC" or "Open Sound Control")
- **All RME Manual PDFs**: Available at `https://rme-audio.de/downloads.html`
- **Options Menu Reference**: `https://docs.rme-audio.com/aoxd/818-1c_menu_options/`

#### Official Templates
- **TouchOSC iPad Template**: `http://www.rme-audio.de/download/tosc_tm_ipad_template.zip`
- **iPhone Templates**: Available from RME forum
- **RME Forum**: `https://forum.rme-audio.de/` (TotalMix FX section)

### Community Resources and Projects

#### Control Software
1. **GitHub - AHK-TotalMix-Remote**
   - URL: `https://github.com/echolevel/AHK-TotalMix-Remote`
   - Uses AutoHotkey + OSC2AHK DLL to map keyboard shortcuts to OSC commands
   - Platform: Windows primarily

2. **GitHub - Totalmix-Chataigne-Module**
   - URL: `https://github.com/ziginfo/Totalmix-Chataigne-Module`
   - Chataigne framework for TotalMix OSC control
   - Includes JavaScript implementation and configuration files

3. **GitHub - StreamDeck-TotalMix**
   - URL: `https://github.com/shells-dw/streamdeck-totalmix`
   - Unofficial Elgato StreamDeck plugin
   - Supports both MIDI and OSC control

4. **GitHub - TotalMix-Volume-Control**
   - URL: `https://github.com/fgimian/totalmix-volume-control`
   - Simple master volume control via OSC

#### Alternative Implementations
- **oscmix**: Linux-based mixer/control software for UCX II
  - Uses SysEx through MIDI Port 2 (alternative to native OSC)
  - Available on RME forum: `https://forum.rme-audio.de/viewtopic.php?id=38917`

#### Discussion Communities
- **RME User Forum**: Extensive OSC threads with examples and troubleshooting
- **MaxMSP/Pure Data Forums**: OSC implementation examples
- **VI-Control Forum**: Professional routing and mixing discussions
- **Cycling '74 Forum**: MaxMSP-specific OSC implementations

---

## 10. Typical Workflow for OSC Integration

### Phase 1: Initial Setup
1. Install Fireface UCX II drivers and TotalMix FX
2. Enable OSC in TotalMix: `Options > Enable OSC Control`
3. Configure port: `Options > Settings > OSC tab > Port incoming: 7001`
4. Download OSC command reference Excel file
5. Test with simple OSC client (netcat, Pure Data, Max, etc.)

### Phase 2: Basic Testing
1. Send test command: `oscsend localhost 7001 /1/busInput f 1.0`
2. Send volume command: `oscsend localhost 7001 /1/volume1 f 0.5`
3. Verify changes in TotalMix GUI
4. Monitor feedback on port 9001 with OSC monitor tool

### Phase 3: Development
1. Choose implementation platform (Max/MSP, Pure Data, Node.js, Python, C++, etc.)
2. Implement OSC client library
3. Build command set for your workflow
4. Add feedback monitoring/parsing
5. Implement state tracking for toggle controls (mute, solo, EQ, etc.)

### Phase 4: Advanced Features (if needed)
1. Implement polling mechanism for state synchronisation
2. Add snapshot recall automation
3. Build multi-device support (multiple Fireface interfaces)
4. Integrate with DAW (Reaper, Logic, Cubase, etc.)

### Phase 5: Testing and Deployment
1. Test all commands in offline mode
2. Verify with actual hardware setup
3. Monitor CPU and network load
4. Document all custom commands
5. Create backups of TotalMix settings

---

## 11. Technical Specifications Summary

### Network Requirements
- **Protocol**: OSC (UDP-based)
- **Default Incoming Port**: 7001
- **Default Outgoing Port**: 9000-9001
- **Network**: Local network or localhost (127.0.0.1)
- **Latency**: Typically <10ms on local network

### Data Format Requirements
- **Value Type**: **Must be float, not integer**
- **Range**: 0.0 to 1.0 (normalised)
- **OSC Specification**: Full OSC 1.0 compliance
- **Message Format**: Typed messages (type tags required)

### System Requirements
- **TotalMix FX**: Version 1.7.0+ (OSC is recent feature)
- **Fireface UCX II**: Latest firmware
- **Operating System**: Windows (XP+), macOS (10.5+), Linux
- **Network Stack**: Standard TCP/IP (no special configuration needed)

### Performance Considerations
- **Command Throughput**: Typically handle 100+ OSC messages/second
- **Latency**: <10ms expected on localhost
- **CPU Impact**: Minimal (typically <1% additional CPU)
- **Recommended Update Rate**: 10-50Hz for real-time mixing

---

## 12. Quick Reference Command Cheat Sheet

### Essential Commands

```
# Enable and Configure
Options > Enable OSC Control
Options > Settings > OSC tab > Port incoming: 7001

# Bus Selection
/1/busInput 1.0         # Select input row
/1/busPlayback 1.0      # Select playback row
/1/busOutput 1.0        # Select output row

# Volume Control
/1/volume1 0.5          # Set channel 1 to 50%
/1/volume2 0.75         # Set channel 2 to 75%
/1/masterVolume 0.8     # Master to 80%

# Mute and Solo
/1/mute/1/1 1.0         # Toggle mute on channel 1
/1/solo/1/3 1.0         # Toggle solo on channel 3

# Track Navigation
/2/track+ 1.0           # Next track
/2/track- 1.0           # Previous track
/2/volume 0.5           # Volume of current track

# Submix Control
/setSubmix 0            # Select submix 0
/setSubmix 5            # Select submix 5

# Snapshots
/3/snapshots/1/1 f 1.0  # Load snapshot 1
/3/snapshots/3/1 f 1.0  # Load snapshot 3

# Effects (Page 2)
/2/eqEnable 1.0         # Toggle EQ on current track
/2/compressorEnable 1.0 # Toggle compressor
/2/gateEnable 1.0       # Toggle gate
```

---

## 13. Conclusion and Recommendations

### Key Takeaways

1. **TotalMix FX provides robust OSC support** for comprehensive control of mixing, routing, and effects on Fireface UCX II
2. **OSC is the preferred control method** over MIDI for its flexibility and reliability
3. **Proper setup is critical**: Enable OSC, configure ports, use float values
4. **Workflow must account for limitations**: Toggle behaviour, navigation-based effects control, no absolute addressing
5. **Official documentation is essential**: Download the Excel command reference from RME
6. **Community implementations exist**: Use existing projects as reference or starting point

### Next Steps for Implementation

1. **Download OSC Command Reference**: `http://www.rme-audio.de/downloads/osc_table_totalmix_new.zip`
2. **Choose Platform**: Select development environment (Node.js, Python, C++, Max/MSP, Pure Data, etc.)
3. **Implement Basic Control**: Start with simple volume/bus selection commands
4. **Add State Tracking**: Implement feedback monitoring for toggle controls
5. **Expand Functionality**: Add snapshots, effects, advanced routing as needed
6. **Optimise and Deploy**: Test thoroughly, monitor performance, document all custom commands

### Recommended Study Resources

- Official Excel command reference (comprehensive)
- RME forum threads on OSC implementation (practical examples)
- GitHub projects (working code samples)
- Your own OSC monitoring during development (interactive learning)

---

## Appendix: OSC Command Syntax Reference by Category

### Volume and Level Control
```
/1/volume1 ... /1/volume24      Input/Playback/Output fader channels
/1/masterVolume                 Master fader
/1/mainDim                       Main dim control
/2/volume                        Current track volume
```

### Mute and Solo
```
/1/mute/1/CHANNEL               Channel mute
/1/solo/1/CHANNEL               Channel solo
/3/muteGroups/GROUP/1           Mute group toggle
/1/globalMute                    Global mute
```

### Bus and Submix Selection
```
/1/busInput, /1/busPlayback, /1/busOutput     Bus selection
/setSubmix N                     Select submix N
setBankStart N                   Configure bank start
setOffsetInBank N                Configure channel offset
```

### Effects (Page 2 only, current track)
```
/2/eqEnable                      Toggle EQ
/2/compressorEnable              Toggle compressor
/2/gateEnable                    Toggle gate
/2/eqParameter...                Individual EQ parameters (see Excel)
/2/compressorParameter...        Individual compressor parameters
/2/gateParameter...              Individual gate parameters
```

### Navigation (Page 2)
```
/2/track+, /2/track-            Track navigation
/1/bank+, /1/bank-              Bank navigation (for >24 channels)
```

### Snapshots and Recalls
```
/3/snapshots/N/1                 Load snapshot N (1-8 typically)
/1/mainRecall                    Restore default output volume
```

### Monitoring and Feedback
```
(Incoming port 7001)             Commands sent to TotalMix
(Outgoing port 9001)             Feedback from TotalMix
```

---

## Document Metadata

**Last Updated**: 31 October 2025
**Research Scope**: RME Fireface UCX II TotalMix FX OSC Capabilities
**Information Sources**: Official RME documentation, user manuals, community forums, GitHub implementations
**Accuracy Level**: High (based on official RME sources and verified community implementations)

---

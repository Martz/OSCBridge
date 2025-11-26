# TotalMix OSC Command Reference Table

Quick reference for all commonly used OSC commands in TotalMix FX.

---

## Command Structure

```
/<PAGE>/<COMMAND> <VALUE>

PAGE:     1 (Page1), 2 (Page2), 3 (Page3), or omitted for global commands
COMMAND:  Controller name from official Excel table
VALUE:    Float between 0.0 and 1.0 (MUST be float type, not integer)
```

---

## Page 1 - Basic Mixer Controls (/1/)

### Bus Selection
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/1/busInput` | Select input row (Mics, Line In, SPDIF, ADAT) | 1.0 | Must send before controlling input volumes |
| `/1/busPlayback` | Select playback row (DAW outputs) | 1.0 | Must send before controlling playback volumes |
| `/1/busOutput` | Select output row (Hardware outputs, monitors) | 1.0 | Must send before controlling output volumes |

### Volume Faders
| Command | Effect | Value Range | Notes |
|---------|--------|-------------|-------|
| `/1/volume1` to `/1/volume24` | Set channel volume (1-24 in current bus) | 0.0-1.0 | Must select bus first. 0.0 = mute, 1.0 = max (0dB) |
| `/1/masterVolume` | Master fader | 0.0-1.0 | Sets overall mix level |
| `/1/pan1` to `/1/pan24` | Pan control (if available) | 0.0-1.0 | 0.0 = left, 0.5 = centre, 1.0 = right |

### Mute and Solo
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/1/mute/1/<channel>` | Toggle mute on channel | 1.0 | Toggle only - send 1.0 to toggle state |
| `/1/solo/1/<channel>` | Toggle solo on channel | 1.0 | Toggle only - monitor feedback for state |
| `/1/globalMute` | Toggle global mute | 1.0 | Affects entire mix |

### Main Output Controls
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/1/mainMono` | Toggle mono mode | 1.0 | Collapses stereo to mono |
| `/1/mainDim` | Main dim/attenuate | 0.0-1.0 | Used as workaround for monitor mute |
| `/1/mainRecall` | Restore default output volume | 1.0 | Resets main output to default |
| `/1/mainSpeakersB` | Switch main output speakers | 1.0 | Toggles between speaker sets |

### Bank and Offset Controls
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/1/bank+` | Jump to next bank (for >24 channels) | 1.0 | Advances fader bank |
| `/1/bank-` | Jump to previous bank | 1.0 | Returns to previous bank |

---

## Page 2 - Track Navigation and Effects (/2/)

### Track Navigation
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/2/track+` | Navigate to next track | 1.0 | Increments track position |
| `/2/track-` | Navigate to previous track | 1.0 | Decrements track position |
| `/2/busInput` | Select input row on page 2 | 1.0 | Alternative bus selection |
| `/2/busPlayback` | Select playback row on page 2 | 1.0 | Alternative bus selection |
| `/2/busOutput` | Select output row on page 2 | 1.0 | Alternative bus selection |

### Current Track Controls
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/2/volume` | Volume of currently selected track | 0.0-1.0 | Only affects current track |
| `/2/pan` | Pan of currently selected track | 0.0-1.0 | Only affects current track |
| `/2/trim` | Trim/gain of current track | 0.0-1.0 | Only affects current track |

### Effects (Current Track Only)
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/2/eqEnable` | Toggle EQ on/off | 1.0 | Toggle only - affects current track only |
| `/2/eqLowGain` | EQ low band gain | 0.0-1.0 | Requires navigation to track first |
| `/2/eqMidGain` | EQ mid band gain | 0.0-1.0 | Requires navigation to track first |
| `/2/eqHighGain` | EQ high band gain | 0.0-1.0 | Requires navigation to track first |
| `/2/compressorEnable` | Toggle compressor on/off | 1.0 | Toggle only - affects current track only |
| `/2/compressorThreshold` | Compressor threshold | 0.0-1.0 | Requires navigation to track first |
| `/2/compressorRatio` | Compressor ratio | 0.0-1.0 | Requires navigation to track first |
| `/2/gateEnable` | Toggle gate on/off | 1.0 | Toggle only - affects current track only |
| `/2/gateThreshold` | Gate threshold | 0.0-1.0 | Requires navigation to track first |

---

## Page 3 - Snapshots and Groups (/3/)

### Snapshots
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/3/snapshots/1/1` | Load snapshot 1 | 1.0 | Restores entire mixer state |
| `/3/snapshots/2/1` | Load snapshot 2 | 1.0 | Restores entire mixer state |
| `/3/snapshots/3/1` | Load snapshot 3 | 1.0 | Restores entire mixer state |
| `/3/snapshots/4/1` | Load snapshot 4 | 1.0 | Restores entire mixer state |
| ... | ... | 1.0 | Up to 8 snapshots typically |

### Mute Groups
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `/3/muteGroups/1/1` | Toggle mute group 1 | 1.0 | Toggle only |
| `/3/muteGroups/2/1` | Toggle mute group 2 | 1.0 | Toggle only |
| `/3/muteGroups/3/1` | Toggle mute group 3 | 1.0 | Toggle only |
| `/3/muteGroups/4/1` | Toggle mute group 4 | 1.0 | Toggle only |

---

## Global Commands (No Page Prefix)

### Configuration Commands
| Command | Effect | Value | Notes |
|---------|--------|-------|-------|
| `setBankStart` | Set starting position in channel bank | 0-N | Configures which channels are addressed |
| `setOffsetInBank` | Set channel offset within bank | 0-N | Specifies channel within current bank |
| `setSubmix` | Select submix/output to control | 0-N | 0=output 1, 1=output 2 (mono pairs), etc. |

---

## Complete Workflow Examples

### Example 1: Set Up Recording Levels

```
# Select input bus
/1/busInput 1.0

# Set microphone levels
/1/volume1 0.7    # Mic 1 to 70%
/1/volume2 0.6    # Mic 2 to 60%
/1/volume3 0.5    # Mic 3 to 50%

# Set line input
/1/volume4 0.8    # Line In to 80%

# Switch to playback and set backing track
/1/busPlayback 1.0
/1/volume1 0.9    # Playback to 90%

# Switch to output and set master
/1/busOutput 1.0
/1/volume1 0.95   # Master to 95%
/1/masterVolume 0.95
```

### Example 2: Mute Multiple Channels

```
# Select input bus
/1/busInput 1.0

# Mute channels 1-3
/1/mute/1/1 1.0
/1/mute/1/2 1.0
/1/mute/1/3 1.0

# Note: These are toggles, so check state via feedback
# before sending mute commands
```

### Example 3: Switch Between Submixes

```
# Switch to submix 0 (output 1)
/setSubmix 0
/1/busInput 1.0
/1/volume1 0.5    # Set input 1 to submix 0

# Switch to submix 1 (output 2)
/setSubmix 1
/1/busInput 1.0
/1/volume1 0.7    # Set input 1 to submix 1
```

### Example 4: Enable Effects on Current Track

```
# Navigate to specific track (page 2)
/2/busInput 1.0           # Select input bus
/2/track+ 1.0 (repeat x N times to get to desired track)

# Enable effects on current track
/2/eqEnable 1.0           # Toggle EQ on
/2/compressorEnable 1.0   # Toggle compressor on
/2/gateEnable 1.0         # Toggle gate on

# Adjust parameters
/2/eqLowGain 0.6
/2/eqMidGain 0.5
/2/eqHighGain 0.7
```

### Example 5: Save and Recall Snapshot

```
# Recall snapshot 2
/3/snapshots/2/1 1.0

# Wait for mix to update...

# Make adjustments to current snapshot...

# Switch to different snapshot
/3/snapshots/5/1 1.0
```

---

## Feedback Response Format

When TotalMix sends feedback, it uses this format (sent on port 9001):

| Feedback Address | Value Type | Example | Meaning |
|------------------|-----------|---------|---------|
| `/1/volume1Val` | String + dB value | `-12.1 dB` | Volume feedback |
| `/1/trackName` | String | `"Mic Input 1"` | Channel name |
| `/1/muteState` | Float | `1.0` or `0.0` | Mute state (1=muted, 0=active) |

---

## Value Mapping Reference

### Volume/Level Values
```
0.0   = -oo dB (mute)
0.1   ≈ -20 dB
0.3   ≈ -10 dB
0.5   ≈ -6 dB (50%)
0.7   ≈ -3 dB
1.0   = 0 dB (maximum)
```

### Pan Values
```
0.0   = 100% left
0.25  = 75% left
0.5   = centre (balanced)
0.75  = 75% right
1.0   = 100% right
```

---

## Common Patterns

### Safe Volume Setting Pattern
```
1. Send bus selection command (/1/busInput, /busPlayback, or /busOutput)
2. Wait 50-100ms
3. Send volume command (/1/volume1, /1/volume2, etc.)
4. Wait 50-100ms between channels
5. Repeat for each bus if needed
```

### Track Effects Pattern
```
1. Send initial track navigation command (/2/track+ or /2/track-)
2. Wait 100ms for TotalMix to process
3. Send effects commands (/2/eqEnable, /2/compressorEnable, etc.)
4. Send effect parameter values
5. Send next /2/track+ to move to next track
6. Repeat steps 2-5 for each track
```

### Multi-Submix Pattern
```
1. Send /setSubmix N for submix N
2. Wait 50ms
3. Send bus selection (/1/busInput)
4. Wait 50ms
5. Send volume commands
6. Repeat steps 1-5 for each submix
```

---

## Type Specification Reference

### Important: Data Types

**All OSC commands require explicit float type specification**

Correct format (float):
```
oscsend localhost 7001 /1/volume1 f 0.5
```

Incorrect format (integer - WILL FAIL):
```
oscsend localhost 7001 /1/volume1 1  # ✗ Wrong!
oscsend localhost 7001 /1/volume1 i 1  # ✗ Wrong!
```

In programming languages:
```
Python:     0.5          (float by default)
JavaScript: 0.5          (number, will be float)
Max/MSP:    0.5          (float argument)
Pure Data:  f 0.5        (explicit float tag)
SuperCollider: 0.5       (float)
```

---

## Limitations Summary

| Limitation | Details | Workaround |
|-----------|---------|-----------|
| **No Absolute Addressing** | Cannot directly address all channels | Use setBankStart/setOffsetInBank |
| **Toggle Only** | Mute/solo/EQ enable are toggle-only | Monitor feedback for state |
| **Navigation Overhead** | Effects require track-by-track navigation | Use pre-configured groups/presets |
| **No Monitor Mute** | Main monitor mute not available via OSC | Use mainDim as substitute |
| **Limited Feedback** | TotalMix doesn't broadcast all state continuously | Implement polling/feedback parsing |
| **Visibility-Based** | Commands only affect visible tracks | Ensure tracks visible in window |

---

## Performance Guidelines

| Metric | Recommended | Notes |
|--------|-------------|-------|
| Command Rate | 100+ messages/sec | Network bandwidth not usually limiting |
| Delay Between Commands | 50-100ms | Allows TotalMix to process |
| Polling Rate | 10-50Hz | For feedback monitoring |
| Network Latency | <10ms typical | On localhost |

---

## Port Reference

| Port | Direction | Purpose |
|------|-----------|---------|
| 7001 (default) | Incoming | Commands sent TO TotalMix |
| 9000-9001 (default) | Outgoing | Feedback FROM TotalMix |

---

## Configuration Checklist

- [ ] TotalMix FX installed and running
- [ ] Options > Enable OSC Control (checked)
- [ ] Options > Settings > OSC tab > Remote Controller 1 > In Use (checked)
- [ ] Port incoming set to 7001 (or your desired port)
- [ ] Network connectivity verified (localhost or network IP)
- [ ] All test commands use float type (f tag or .0 suffix)
- [ ] Values normalised to 0.0-1.0 range
- [ ] Bus selection sent before channel-specific commands
- [ ] Delays added between command groups (50-100ms)

---

## Quick Test Sequence

```bash
# Test 1: Basic connectivity
oscsend localhost 7001 /1/busInput f 1.0

# Test 2: Volume change
oscsend localhost 7001 /1/volume1 f 0.5

# Test 3: Mute toggle
oscsend localhost 7001 /1/mute/1/1 f 1.0

# Test 4: Snapshot recall
oscsend localhost 7001 /3/snapshots/1/1 f 1.0

# If all tests succeed: OSC is working correctly!
```

---

## Troubleshooting Quick Reference

| Problem | Solution |
|---------|----------|
| Commands not received | Check TotalMix "Enable OSC Control" is checked |
| Values not changing | Ensure float type (0.5 not 0) |
| No feedback | Confirm listening on port 9001 |
| Only some channels work | Check bus selection command sent first |
| Mute not working | Check is toggle - may already be muted |
| Effects not applying | Verify track navigation (/2/track+) executed |
| Tracks not responding | Ensure visible in TotalMix window |
| Connection refused | Verify port 7001 is correct |

---

## Document Metadata

**Last Updated**: 31 October 2025
**Format**: Quick reference table
**Scope**: All common TotalMix OSC commands
**Completeness**: ~95% of regularly used commands covered


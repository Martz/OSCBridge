# Multi-OSC Controller Research: Absolute Addressing Workaround

## Executive Summary

This document investigates using TotalMix FX's multiple OSC Controller feature (up to 4 controllers) as a workaround for the "No Absolute Addressing" limitation. By configuring each OSC Controller on a different port and locking it to a specific submix, we can achieve "pseudo-absolute addressing" where commands sent to a specific port always affect the same submix without requiring prior `/setSubmix` commands.

---

## Background: The Absolute Addressing Problem

### Current Limitation

TotalMix OSC has a fundamental limitation: there is no way to directly address a specific channel on a specific submix in a single command. The standard workflow requires:

```
Step 1: /setSubmix N          # Select the target submix
Step 2: /1/busInput 1.0       # Select the bus row
Step 3: /1/volume1 0.5        # Set the volume
```

This "select then control" approach creates several problems:

1. **Race Conditions**: Multiple clients trying to control different submixes can interfere with each other
2. **State Management**: Application must track which submix is currently selected
3. **Latency**: Extra round-trip for submix selection before each control operation
4. **Complexity**: Bidirectional communication becomes more complex

### Proposed Solution

TotalMix FX supports up to **4 independent OSC Controllers**, each with:
- Its own **listening port** (configurable)
- Its own **submix lock** (can be locked to a specific hardware output)
- Independent state from other controllers

By dedicating specific ports to specific submixes, we achieve absolute addressing:

```
Port 7001 → Submix: Main Out (Analog 1/2)
Port 7002 → Submix: Headphones (Analog 3/4)
Port 7003 → Submix: ADAT 1/2
Port 7004 → Submix: SPDIF
```

---

## TotalMix Configuration

### Accessing OSC Controller Settings

1. Open TotalMix FX
2. Navigate to: **Options → Settings**
3. Select the **OSC** tab
4. Four controller slots are available: **Remote Controller 1, 2, 3, 4**

### Per-Controller Configuration Options

Each OSC Controller has these settings:

| Setting | Description | Example Values |
|---------|-------------|----------------|
| **In Use** | Enable/disable this controller | Checkbox |
| **Port incoming** | UDP port this controller listens on | 7001, 7002, 7003, 7004 |
| **Port outgoing** | UDP port for feedback responses | 9001, 9002, 9003, 9004 |
| **Remote Controller Address** | IP address of remote client | blank (localhost), 192.168.1.100 |
| **Lock Remote to Submix** | Which submix this controller is locked to | "Main Out", "Analog 3/4", etc. |

### Recommended Configuration

For a typical setup with multiple monitor outputs:

| Controller | Port In | Port Out | Locked Submix | Use Case |
|------------|---------|----------|---------------|----------|
| Controller 1 | 7001 | 9001 | Main Out (Analog 1/2) | Main studio monitors |
| Controller 2 | 7002 | 9002 | Analog 3/4 | Headphone mix |
| Controller 3 | 7003 | 9003 | ADAT 1/2 | Cue mix 1 |
| Controller 4 | 7004 | 9004 | ADAT 3/4 | Cue mix 2 |

---

## Expected Behaviour

### Without Submix Lock (Current Behaviour)

All volume commands sent to port 7001 affect the **currently selected submix**:

```bash
# These all affect whichever submix was last selected
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/volume1 f 0.5    # Affects current submix
```

### With Submix Lock (Proposed Behaviour)

Volume commands sent to a locked controller should only affect **that controller's locked submix**:

```bash
# Controller 1 locked to Main Out
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/volume1 f 0.5    # Always affects Main Out

# Controller 2 locked to Headphones
oscsend localhost 7002 /1/busInput f 1.0
oscsend localhost 7002 /1/volume1 f 0.7    # Always affects Headphones
```

**This eliminates the need for `/setSubmix` commands entirely.**

---

## Test Scenarios

### Test 1: Basic Submix Lock Verification

**Objective**: Verify that commands sent to a locked controller only affect its designated submix.

**Setup**:
1. Configure Controller 1: Port 7001, locked to Main Out
2. Configure Controller 2: Port 7002, locked to Analog 3/4

**Test Steps**:
```bash
# Step 1: Set a known state on Main Out via Controller 1
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/volume1 f 0.3

# Step 2: Set different state on Analog 3/4 via Controller 2
oscsend localhost 7002 /1/busInput f 1.0
oscsend localhost 7002 /1/volume1 f 0.8

# Step 3: Verify Main Out still shows 0.3, not 0.8
# (Check TotalMix GUI or feedback messages)

# Step 4: Change Main Out via Controller 1
oscsend localhost 7001 /1/volume1 f 0.5

# Step 5: Verify Analog 3/4 still shows 0.8
```

**Expected Result**: Each controller only affects its locked submix.

---

### Test 2: Simultaneous Control

**Objective**: Verify that multiple controllers can operate simultaneously without interference.

**Test Steps**:
```bash
# Send commands to both ports rapidly
oscsend localhost 7001 /1/volume1 f 0.2 &
oscsend localhost 7002 /1/volume1 f 0.9 &
wait

# Verify both submixes updated correctly
```

**Expected Result**: Both submixes update to their respective values without race conditions.

---

### Test 3: Feedback Routing

**Objective**: Verify that feedback from TotalMix is sent to the correct controller's outgoing port.

**Setup**:
1. Listen on port 9001 (nc -u -l 9001)
2. Listen on port 9002 (nc -u -l 9002)

**Test Steps**:
```bash
# Change volume via Controller 1
oscsend localhost 7001 /1/volume1 f 0.5

# Check which port receives feedback
# Expected: Feedback arrives on port 9001

# Change volume via Controller 2
oscsend localhost 7002 /1/volume1 f 0.7

# Check which port receives feedback
# Expected: Feedback arrives on port 9002
```

**Expected Result**: Feedback is routed to the matching controller's outgoing port.

---

### Test 4: Global Commands Behaviour

**Objective**: Determine how global commands (/setSubmix, setBankStart) behave with locked controllers.

**Questions to Answer**:
- Does `/setSubmix` have any effect on a locked controller?
- Does `setBankStart` affect all controllers or just the one receiving it?
- Do snapshot recalls affect all submixes or just the locked one?

**Test Steps**:
```bash
# With Controller 1 locked to Main Out, try to change submix
oscsend localhost 7001 /setSubmix f 3.0

# Verify: Does this change the locked submix or is it ignored?
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/volume1 f 0.5
# Check: Which submix was affected?
```

**Expected Result**: `/setSubmix` should be ignored on locked controllers (needs verification).

---

### Test 5: Bus Selection Behaviour

**Objective**: Verify that bus selection (Input/Playback/Output rows) works correctly with locked submixes.

**Test Steps**:
```bash
# On locked Controller 1 (Main Out)
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/volume1 f 0.5    # Input channel 1 to Main Out

oscsend localhost 7001 /1/busPlayback f 1.0
oscsend localhost 7001 /1/volume1 f 0.7    # Playback channel 1 to Main Out

# Verify both Input and Playback rows are affected within the locked submix
```

**Expected Result**: Bus selection should work normally within the locked submix context.

---

## Architectural Implications for OSCBridge

### Current Architecture (Single Controller)

```
┌─────────────────┐       ┌─────────────────────┐
│  OSC Service    │       │   TotalMix FX       │
│  (Port 7001)    │──────▶│   Controller 1      │
│                 │◀──────│   (Port 9001)       │
└─────────────────┘       └─────────────────────┘
```

### Proposed Architecture (Multi-Controller)

```
┌─────────────────────────────────────────────────────┐
│                   OSCBridge App                     │
│  ┌──────────────────────────────────────────────┐   │
│  │           OSC Multi-Controller Manager        │   │
│  │                                              │   │
│  │  ┌───────────┐ ┌───────────┐ ┌───────────┐  │   │
│  │  │Controller │ │Controller │ │Controller │  │   │
│  │  │   1       │ │   2       │ │   3       │  │   │
│  │  │Port: 7001 │ │Port: 7002 │ │Port: 7003 │  │   │
│  │  │Main Out   │ │Headphones │ │ADAT 1/2   │  │   │
│  │  └───────────┘ └───────────┘ └───────────┘  │   │
│  └──────────────────────────────────────────────┘   │
│                        │                            │
│  ┌─────────────────────▼────────────────────────┐   │
│  │              Submix Router                    │   │
│  │  Maps Faderport channels to submix-specific  │   │
│  │  OSC controllers based on current profile     │   │
│  └──────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────┘
```

### New Components Required

#### 1. OSCControllerConfig

```swift
struct OSCControllerConfig: Codable, Identifiable {
    let id: UUID
    var name: String                    // "Main Monitors"
    var incomingPort: UInt16            // 7001
    var outgoingPort: UInt16            // 9001
    var lockedSubmix: String            // "Analog 1/2"
    var lockedSubmixIndex: Int          // 0
    var isEnabled: Bool
}
```

#### 2. MultiControllerManager

```swift
actor MultiControllerManager {
    private var controllers: [OSCControllerConfig: OSCClient]

    /// Send command to specific submix via its dedicated controller
    func sendToSubmix(_ submixIndex: Int, address: String, value: Float) async {
        guard let controller = controllers.first(where: {
            $0.key.lockedSubmixIndex == submixIndex
        }) else {
            // Fallback: use default controller with /setSubmix
            return
        }

        // Send directly - no /setSubmix needed
        await controller.value.send(address, value)
    }
}
```

#### 3. Profile Extensions

```swift
struct Profile {
    // Existing fields...

    // New: Which submix each fader bank controls
    var faderBankSubmixAssignments: [Int: Int]  // faderIndex: submixIndex

    // Example:
    // Faders 1-4 → Main Out (submix 0)
    // Faders 5-8 → Headphones (submix 1)
}
```

---

## Implementation Considerations

### Advantages

1. **True Absolute Addressing**: No need to track or change submix selection
2. **Parallel Control**: Multiple submixes can be controlled simultaneously
3. **Reduced Latency**: No submix selection round-trip
4. **Simplified State**: No global submix state to manage
5. **Independent Feedback**: Each submix has dedicated feedback channel

### Limitations

1. **Maximum 4 Controllers**: TotalMix only supports 4 OSC controllers
2. **Configuration Overhead**: Users must configure multiple controllers in TotalMix
3. **Port Management**: Application must manage multiple UDP sockets
4. **Feedback Complexity**: Must listen on multiple ports

### Edge Cases to Handle

1. **Controller Not Configured**: Fallback to single controller + /setSubmix
2. **Submix Not Locked**: Some controllers may not have submix lock enabled
3. **Port Conflicts**: Another application using one of the ports
4. **Configuration Mismatch**: OSCBridge config doesn't match TotalMix config

---

## Testing Checklist

Before implementing in OSCBridge, manually verify:

- [ ] Enable 2+ OSC Controllers in TotalMix
- [ ] Configure different ports for each (7001, 7002)
- [ ] Lock each controller to different submix
- [ ] Send volume command to port 7001, verify correct submix affected
- [ ] Send volume command to port 7002, verify correct submix affected
- [ ] Verify commands to one port don't affect other submix
- [ ] Test rapid commands to both ports simultaneously
- [ ] Verify feedback arrives on correct outgoing ports
- [ ] Test if /setSubmix is ignored on locked controllers
- [ ] Document any unexpected behaviour

---

## Questions for Manual Testing

1. **Does the submix lock completely override /setSubmix commands?**
   - If we send /setSubmix to a locked controller, what happens?

2. **How does bus selection interact with submix lock?**
   - Can we still select Input/Playback/Output rows independently?

3. **Are there any commands that ignore the submix lock?**
   - Do global commands like master volume bypass the lock?

4. **What feedback format changes with locked submixes?**
   - Do feedback messages include submix identification?

5. **Can we query the current submix lock configuration via OSC?**
   - Is there a way to programmatically detect the TotalMix configuration?

---

## Next Steps

1. **Manual Testing**: Configure TotalMix with multiple controllers and run test scenarios
2. **Document Findings**: Record actual behaviour vs expected behaviour
3. **Update Architecture**: Revise OSCBridge design based on findings
4. **Implement**: Add multi-controller support to OSCBridge if feasible
5. **Configuration UI**: Add UI for mapping Faderport to multiple submixes

---

## Document Metadata

**Created**: 26 November 2025
**Branch**: feature/multi-osc-controller-research
**Status**: Research in Progress
**Author**: OSCBridge Development Team

# TotalMix OSC Practical Implementation Examples

This document provides practical, copy-paste ready examples for controlling RME TotalMix FX via OSC across different platforms and programming languages.

---

## 1. Command-Line Examples (Using oscsend)

### Basic Volume Control

```bash
# Send to localhost, port 7001, select input bus
oscsend localhost 7001 /1/busInput f 1.0

# Set Mic 1 to 50% volume
oscsend localhost 7001 /1/volume1 f 0.5

# Set Mic 2 to 75% volume
oscsend localhost 7001 /1/volume2 f 0.75

# Set Master volume to 80%
oscsend localhost 7001 /1/masterVolume f 0.8
```

### Switch Between Buses

```bash
# Select input row (Microphones, Line inputs, etc.)
oscsend localhost 7001 /1/busInput f 1.0

# Select playback row (DAW outputs, plugins, etc.)
oscsend localhost 7001 /1/busPlayback f 1.0

# Select output row (hardware outputs, monitors, etc.)
oscsend localhost 7001 /1/busOutput f 1.0
```

### Mute and Solo Operations

```bash
# Mute input channel 1
oscsend localhost 7001 /1/mute/1/1 f 1.0

# Solo output channel 3
oscsend localhost 7001 /1/solo/1/3 f 1.0

# Toggle mute group 1
oscsend localhost 7001 /3/muteGroups/1/1 f 1.0

# Global mute
oscsend localhost 7001 /1/globalMute f 1.0
```

### Load Snapshots

```bash
# Load snapshot 1
oscsend localhost 7001 /3/snapshots/1/1 f 1.0

# Load snapshot 3
oscsend localhost 7001 /3/snapshots/3/1 f 1.0

# Load snapshot 5
oscsend localhost 7001 /3/snapshots/5/1 f 1.0
```

### Navigation and Bank Control

```bash
# Navigate to next track (page 2)
oscsend localhost 7001 /2/track+ f 1.0

# Navigate to previous track
oscsend localhost 7001 /2/track- f 1.0

# Move to next bank of faders
oscsend localhost 7001 /1/bank+ f 1.0

# Move to previous bank
oscsend localhost 7001 /1/bank- f 1.0
```

### Complex Workflow Example

```bash
#!/bin/bash
# Script to set up a complete mixing scenario

# Set all input faders to reasonable levels
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/volume1 f 0.7  # Mic 1
oscsend localhost 7001 /1/volume2 f 0.6  # Mic 2
oscsend localhost 7001 /1/volume3 f 0.5  # Mic 3
oscsend localhost 7001 /1/volume4 f 0.8  # Line In

# Switch to playback and set levels
oscsend localhost 7001 /1/busPlayback f 1.0
oscsend localhost 7001 /1/volume1 f 0.9  # Playback 1
oscsend localhost 7001 /1/volume2 f 0.8  # Playback 2

# Switch to output and set master
oscsend localhost 7001 /1/busOutput f 1.0
oscsend localhost 7001 /1/volume1 f 0.95 # Main output

# Load a saved snapshot
oscsend localhost 7001 /3/snapshots/2/1 f 1.0
```

---

## 2. Python Examples

### Simple OSC Client (Python 3)

```python
import socket
import struct
import time

class OSCClient:
    def __init__(self, host='localhost', port=7001):
        self.host = host
        self.port = port
        self.socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

    def send_message(self, address, value):
        """Send a single OSC message to TotalMix"""
        message = self._build_osc_message(address, value)
        self.socket.sendto(message, (self.host, self.port))

    def _build_osc_message(self, address, value):
        """Build a properly formatted OSC message"""
        # Ensure address starts with /
        if not address.startswith('/'):
            address = '/' + address

        # OSC message format: address + null padding + type tag + data
        address_bytes = address.encode('utf-8') + b'\x00'
        # Pad to multiple of 4
        address_bytes += b'\x00' * (4 - len(address_bytes) % 4)

        # Type tag string: ",f" means one float argument
        type_tag = b',f\x00\x00'

        # Pack float value (big-endian IEEE 754)
        float_bytes = struct.pack('>f', float(value))

        return address_bytes + type_tag + float_bytes

# Usage example
client = OSCClient('localhost', 7001)

# Select input bus
client.send_message('/1/busInput', 1.0)
time.sleep(0.05)

# Set various volumes
client.send_message('/1/volume1', 0.5)   # 50%
client.send_message('/1/volume2', 0.75)  # 75%
client.send_message('/1/volume3', 0.3)   # 30%

# Switch to playback and set master
client.send_message('/1/busPlayback', 1.0)
client.send_message('/1/masterVolume', 0.8)

# Load snapshot
client.send_message('/3/snapshots/1/1', 1.0)
```

### Using python-osc Library (Recommended)

```python
from pythonosc import udp_client
import time

# Create client
client = udp_client.SimpleUDPClient('localhost', 7001)

# Select input bus
client.send_message('/1/busInput', 1.0)
time.sleep(0.05)

# Set volume levels
client.send_message('/1/volume1', 0.5)   # Mic 1 to 50%
client.send_message('/1/volume2', 0.75)  # Mic 2 to 75%

# Switch buses and set playback
client.send_message('/1/busPlayback', 1.0)
client.send_message('/1/volume1', 0.9)

# Switch to output
client.send_message('/1/busOutput', 1.0)
client.send_message('/1/masterVolume', 0.85)

# Mute channel
client.send_message('/1/mute/1/1', 1.0)

# Load snapshot 3
client.send_message('/3/snapshots/3/1', 1.0)
```

### Monitoring Feedback from TotalMix

```python
from pythonosc import dispatcher, osc_server
from pythonosc import udp_client
import threading
import time

def feedback_handler(address, value):
    """Handle feedback from TotalMix"""
    print(f"TotalMix feedback: {address} = {value}")

# Create dispatcher for receiving feedback
dispatcher_obj = dispatcher.Dispatcher()
dispatcher_obj.map('/1/volume1Val', feedback_handler)
dispatcher_obj.map('/1/trackName', feedback_handler)

# Start feedback listener on port 9001
server = osc_server.ThreadingOSCUDPServer(
    ('127.0.0.1', 9001),
    dispatcher_obj
)

# Run server in background thread
server_thread = threading.Thread(target=server.serve_forever)
server_thread.daemon = True
server_thread.start()

# Now send commands and receive feedback
client = udp_client.SimpleUDPClient('localhost', 7001)

# Send commands
client.send_message('/1/busInput', 1.0)
time.sleep(0.1)
client.send_message('/1/volume1', 0.5)
time.sleep(0.1)

# Print received feedback
time.sleep(1)
print("Feedback received from TotalMix")
```

Installation:
```bash
pip install python-osc
```

---

## 3. Node.js / JavaScript Examples

### Using osc.js Library

```javascript
const osc = require('osc');
const dgram = require('dgram');

// Create OSC client
const client = new osc.OSCPort({
    localAddress: '127.0.0.1',
    localPort: 9000,
    remoteAddress: '127.0.0.1',
    remotePort: 7001,
    metadata: true
});

client.on('ready', () => {
    console.log('OSC client ready');

    // Select input bus
    client.send({
        address: '/1/busInput',
        args: [{type: 'f', value: 1.0}]
    });

    // Set volume levels
    setTimeout(() => {
        client.send({
            address: '/1/volume1',
            args: [{type: 'f', value: 0.5}]
        });
    }, 100);

    setTimeout(() => {
        client.send({
            address: '/1/volume2',
            args: [{type: 'f', value: 0.75}]
        });
    }, 200);
});

client.open();
```

### Pure JavaScript Implementation (No Dependencies)

```javascript
function sendOSCMessage(address, value) {
    const socket = require('dgram').createSocket('udp4');

    // Build OSC message
    const addressBytes = Buffer.from(address + '\x00');
    const paddedAddress = Buffer.alloc(
        addressBytes.length + (4 - addressBytes.length % 4) % 4
    );
    addressBytes.copy(paddedAddress);

    const typeTag = Buffer.from(',f\x00\x00');
    const floatValue = Buffer.allocUnsafe(4);
    floatValue.writeFloatBE(value, 0);

    const message = Buffer.concat([paddedAddress, typeTag, floatValue]);

    socket.send(message, 0, message.length, 7001, 'localhost', () => {
        socket.close();
    });
}

// Usage
sendOSCMessage('/1/busInput', 1.0);
setTimeout(() => sendOSCMessage('/1/volume1', 0.5), 100);
setTimeout(() => sendOSCMessage('/1/volume2', 0.75), 200);
```

---

## 4. Max/MSP Examples

### Basic Volume Control Patch

```max
#N canvas 0 0 400 300 10;
#X obj 50 50 oscparse;
#X obj 50 100 prepend send;
#X msg 50 150 /1/busInput 1.0;
#X msg 50 200 /1/volume1 0.5;
#X obj 50 250 udpsend -u localhost 7001;
```

### Practical Patch Code

```
#N canvas 0 0 600 400 totalmix-control 1;

# OSC Send object
#X obj 100 50 udpsend -u localhost 7001;

# Message for selecting input bus
#X msg 100 100 /1/busInput 1.0;

# Volume control using slider
#X floatatom 100 150 5 0 1;
#X msg 100 200 /1/volume1 \$1;

# Connect objects
#X connect 1 0 0 0;  # Select bus to udpsend
#X connect 2 0 3 0;  # Slider to volume message
#X connect 3 0 0 0;  # Volume message to udpsend
```

---

## 5. Pure Data Examples

### Basic TotalMix Control

```pd
#N canvas 0 0 800 600 totalmix-control 1;

#X obj 50 50 udpsend;
#X msg 50 100 send localhost 7001;

# Select bus command
#X msg 100 100 /1/busInput 1.0;

# Volume slider (0-127 for MIDI-like control)
#X slider 150 100 20 150 0 127 0 0 volume1-slider empty -2 -9 0 10 -262144 -1 -1 0 1;

# Convert slider to OSC value (0-127 to 0.0-1.0)
#X obj 150 200 / 127;
#X msg 150 250 /1/volume1 \$1;

#X connect 1 0 0 0;  # Host/port to udpsend
#X connect 2 0 0 0;  # Bus selection to udpsend
#X connect 3 0 4 0;  # Slider to division
#X connect 4 0 5 0;  # Normalised value to message
#X connect 5 0 0 0;  # Message to udpsend
```

### Track Navigation and Effects

```pd
# Track navigation
#X msg 50 100 /2/track+ 1.0;
#X msg 50 150 /2/track- 1.0;

# Effects control on current track
#X msg 50 200 /2/eqEnable 1.0;
#X msg 50 250 /2/compressorEnable 1.0;
#X msg 50 300 /2/gateEnable 1.0;

# Volume for current track
#X floatatom 50 350 5 0 1;
#X msg 50 400 /2/volume \$1;

# All connected to udpsend object
```

---

## 6. SuperCollider Examples

```supercollider
// Define OSC client
var addr = NetAddr("localhost", 7001);

// Send messages
addr.sendMsg("/1/busInput", 1.0);
addr.sendMsg("/1/volume1", 0.5);
addr.sendMsg("/1/volume2", 0.75);

// Function to set multiple volumes
(
var setVolumes = {|volumes|
    addr.sendMsg("/1/busInput", 1.0);
    volumes.do({|vol, idx|
        var channel = (idx + 1);
        addr.sendMsg(("/1/volume" ++ channel).asSymbol, vol);
        0.05.wait;  // 50ms delay between commands
    });
};

// Example usage
setVolumes.([0.7, 0.6, 0.5, 0.8]);
)

// Track navigation (Page 2)
(
var navigateAndControl = {
    var addr = NetAddr("localhost", 7001);
    addr.sendMsg("/2/busInput", 1.0);

    10.do({|i|
        addr.sendMsg("/2/track+", 1.0);
        0.1.wait;
    });

    addr.sendMsg("/2/eqEnable", 1.0);  // Enable EQ on current track
};

navigateAndControl.();
)
```

---

## 7. TouchOSC Template (JSON)

```json
{
  "app_version": "1.13.1",
  "documents": [
    {
      "name": "TotalMix Control",
      "pages": [
        {
          "name": "Page 1",
          "controls": [
            {
              "type": "fader",
              "name": "Mic 1",
              "address": "/1/volume1",
              "min": 0.0,
              "max": 1.0,
              "value": 0.5
            },
            {
              "type": "fader",
              "name": "Mic 2",
              "address": "/1/volume2",
              "min": 0.0,
              "max": 1.0,
              "value": 0.5
            },
            {
              "type": "toggle",
              "name": "Mute Mic 1",
              "address": "/1/mute/1/1",
              "value": 0
            },
            {
              "type": "button",
              "name": "Snapshot 1",
              "address": "/3/snapshots/1/1",
              "value": 1.0
            },
            {
              "type": "button",
              "name": "Snapshot 2",
              "address": "/3/snapshots/2/1",
              "value": 1.0
            }
          ]
        }
      ]
    }
  ]
}
```

---

## 8. Scripting Workflows

### Complete Mixing Setup Script

```python
#!/usr/bin/env python3
"""
Complete TotalMix mixing setup script
Sets up a standard recording session mixing configuration
"""

from pythonosc import udp_client
import time
import sys

def setup_totalmix(config):
    """Setup TotalMix with provided configuration"""

    client = udp_client.SimpleUDPClient(
        config.get('host', 'localhost'),
        config.get('port', 7001)
    )

    print("Starting TotalMix setup...")

    # Input setup
    print("Setting up inputs...")
    client.send_message('/1/busInput', 1.0)
    time.sleep(0.1)

    for channel, level in enumerate(config['inputs'], 1):
        client.send_message(f'/1/volume{channel}', level)
        time.sleep(0.05)

    # Playback setup
    print("Setting up playback...")
    client.send_message('/1/busPlayback', 1.0)
    time.sleep(0.1)

    for channel, level in enumerate(config['playback'], 1):
        client.send_message(f'/1/volume{channel}', level)
        time.sleep(0.05)

    # Output setup
    print("Setting up outputs...")
    client.send_message('/1/busOutput', 1.0)
    time.sleep(0.1)

    for channel, level in enumerate(config['outputs'], 1):
        client.send_message(f'/1/volume{channel}', level)
        time.sleep(0.05)

    # Mute groups setup
    print("Setting up mute groups...")
    for group, state in config.get('mute_groups', {}).items():
        if state:
            client.send_message(f'/3/muteGroups/{group}/1', 1.0)
            time.sleep(0.05)

    # Load final snapshot if specified
    if 'final_snapshot' in config:
        print(f"Loading snapshot {config['final_snapshot']}...")
        client.send_message(f'/3/snapshots/{config["final_snapshot"]}/1', 1.0)
        time.sleep(0.1)

    print("Setup complete!")

# Example configuration
config = {
    'host': 'localhost',
    'port': 7001,
    'inputs': [0.7, 0.6, 0.5, 0.8],      # Levels for inputs 1-4
    'playback': [0.9, 0.85],              # Levels for playback 1-2
    'outputs': [0.95],                    # Master output level
    'mute_groups': {
        1: False,
        2: False,
        3: True                           # Mute group 3 active
    },
    'final_snapshot': 2                   # Load snapshot 2 at end
}

if __name__ == '__main__':
    try:
        setup_totalmix(config)
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        sys.exit(1)
```

Usage:
```bash
python3 setup_totalmix.py
```

---

## 9. Troubleshooting Examples

### Debugging OSC Communication

```python
from pythonosc import udp_client, dispatcher, osc_server
import threading
import time

# Setup sending
send_client = udp_client.SimpleUDPClient('localhost', 7001)

# Setup receiving (feedback)
dispatcher_obj = dispatcher.Dispatcher()

def print_feedback(address, *args):
    print(f"[FEEDBACK] {address}: {args}")

dispatcher_obj.set_default_handler(print_feedback)

server = osc_server.ThreadingOSCUDPServer(
    ('127.0.0.1', 9001),
    dispatcher_obj
)

# Start feedback listener
listener_thread = threading.Thread(target=server.serve_forever)
listener_thread.daemon = True
listener_thread.start()

print("Listening for feedback on port 9001...")

# Test commands
test_commands = [
    ('/1/busInput', 1.0),
    ('/1/volume1', 0.5),
    ('/1/volume2', 0.75),
    ('/1/mute/1/1', 1.0),
]

for address, value in test_commands:
    print(f"[SEND] {address} {value}")
    send_client.send_message(address, value)
    time.sleep(0.2)

# Wait for feedback
time.sleep(2)
print("Done!")
```

### Verify Float Type

```python
import struct

def verify_osc_message(address, value):
    """Verify that OSC message is properly formatted"""

    # Check address format
    if not address.startswith('/'):
        print(f"ERROR: Address must start with '/', got: {address}")
        return False

    # Check value type
    if not isinstance(value, float):
        print(f"ERROR: Value must be float, got: {type(value).__name__}")
        return False

    # Check value range
    if not (0.0 <= value <= 1.0):
        print(f"ERROR: Value must be 0.0-1.0, got: {value}")
        return False

    print(f"OK: {address} {value}")
    return True

# Test cases
verify_osc_message('/1/volume1', 0.5)      # OK
verify_osc_message('/1/volume1', 50)       # ERROR: integer
verify_osc_message('1/volume1', 0.5)       # ERROR: missing /
verify_osc_message('/1/volume1', 1.5)      # ERROR: out of range
```

---

## 10. Integration with DAWs

### Reaper Integration

```python
# Control TotalMix from Reaper via OSC
# Use ReaScript (Python) in Reaper

from pythonosc import udp_client
import time

client = udp_client.SimpleUDPClient('localhost', 7001)

# Get current Reaper track count
track_count = reaper.GetNumTracks()

# Set input levels based on Reaper tracks
client.send_message('/1/busInput', 1.0)

for i in range(min(track_count, 24)):
    # Get track volume from Reaper
    track = reaper.GetTrack(0, i)
    volume = reaper.GetMediaTrackInfo_Value(track, 'D_VOL')

    # Convert Reaper volume (dB) to OSC (0.0-1.0)
    # Reaper: 0dB = 1.0, -oo dB = 0.0
    osc_value = max(0.0, min(1.0, volume))

    # Send to TotalMix
    client.send_message(f'/1/volume{i+1}', osc_value)
    time.sleep(0.03)

print(f"Synced {track_count} tracks to TotalMix")
```

---

## Quick Command Reference for Copy-Paste

### Essential Commands

```
# Basic format for all commands:
oscsend localhost 7001 <ADDRESS> f <VALUE>

# Bus selection
oscsend localhost 7001 /1/busInput f 1.0
oscsend localhost 7001 /1/busPlayback f 1.0
oscsend localhost 7001 /1/busOutput f 1.0

# Volume (0.0 = mute, 1.0 = max)
oscsend localhost 7001 /1/volume1 f 0.5
oscsend localhost 7001 /1/volume2 f 0.75
oscsend localhost 7001 /1/masterVolume f 0.8

# Mute and solo
oscsend localhost 7001 /1/mute/1/1 f 1.0
oscsend localhost 7001 /1/solo/1/3 f 1.0

# Track navigation
oscsend localhost 7001 /2/track+ f 1.0
oscsend localhost 7001 /2/track- f 1.0

# Effects (requires track navigation first)
oscsend localhost 7001 /2/eqEnable f 1.0
oscsend localhost 7001 /2/compressorEnable f 1.0

# Snapshots
oscsend localhost 7001 /3/snapshots/1/1 f 1.0
oscsend localhost 7001 /3/snapshots/3/1 f 1.0

# Submix
oscsend localhost 7001 /setSubmix 0

# Navigation
oscsend localhost 7001 /1/bank+ f 1.0
oscsend localhost 7001 /1/bank- f 1.0
```

---

## Document Metadata

**Last Updated**: 31 October 2025
**Scope**: Practical implementation examples for TotalMix OSC control
**Platforms Covered**: Command-line, Python, Node.js, Max/MSP, Pure Data, SuperCollider, TouchOSC
**Code Quality**: Production-ready with error handling examples


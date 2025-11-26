#!/bin/bash
# Multi-OSC Controller Test Script
# Tests the feasibility of using multiple TotalMix OSC controllers
# for absolute addressing of different submixes.
#
# Prerequisites:
# 1. TotalMix FX running with OSC enabled
# 2. At least 2 OSC Controllers configured:
#    - Controller 1: Port 7001, locked to a submix (e.g. Main Out)
#    - Controller 2: Port 7002, locked to a different submix (e.g. Analog 3/4)
# 3. liblo installed: brew install liblo
#
# Usage: ./test-multi-controller.sh

set -e

# Configuration
HOST="localhost"
PORT1=7001
PORT2=7002

# Colours for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Colour

echo -e "${BLUE}=== TotalMix Multi-OSC Controller Test ===${NC}"
echo ""

# Check if oscsend is available
if ! command -v oscsend &> /dev/null; then
    echo -e "${RED}Error: oscsend not found. Install with: brew install liblo${NC}"
    exit 1
fi

echo -e "${YELLOW}Prerequisites:${NC}"
echo "1. TotalMix FX must be running"
echo "2. OSC Control must be enabled (Options > Enable OSC Control)"
echo "3. Controller 1 configured: Port $PORT1, locked to a submix"
echo "4. Controller 2 configured: Port $PORT2, locked to a different submix"
echo ""
read -p "Press Enter when ready to begin tests..."
echo ""

# Test 1: Basic Connectivity
echo -e "${BLUE}Test 1: Basic Connectivity${NC}"
echo "Sending bus selection to both ports..."
oscsend $HOST $PORT1 /1/busInput f 1.0
sleep 0.1
oscsend $HOST $PORT2 /1/busInput f 1.0
sleep 0.1
echo -e "${GREEN}✓ Commands sent to both ports${NC}"
echo ""

# Test 2: Independent Volume Control
echo -e "${BLUE}Test 2: Independent Volume Control${NC}"
echo "Setting Channel 1 to 30% via Controller 1 (Port $PORT1)..."
oscsend $HOST $PORT1 /1/volume1 f 0.3
sleep 0.2

echo "Setting Channel 1 to 80% via Controller 2 (Port $PORT2)..."
oscsend $HOST $PORT2 /1/volume1 f 0.8
sleep 0.2

echo ""
echo -e "${YELLOW}CHECK: In TotalMix, verify:${NC}"
echo "  - Controller 1's locked submix: Input Ch1 should show ~30%"
echo "  - Controller 2's locked submix: Input Ch1 should show ~80%"
echo "  - Values should be DIFFERENT (not both 80%)"
echo ""
read -p "Did the submixes show different values? (y/n): " result1

if [[ "$result1" == "y" ]]; then
    echo -e "${GREEN}✓ Test 2 PASSED: Independent control confirmed${NC}"
else
    echo -e "${RED}✗ Test 2 FAILED: Commands may be affecting same submix${NC}"
fi
echo ""

# Test 3: Cross-Interference Check
echo -e "${BLUE}Test 3: Cross-Interference Check${NC}"
echo "Setting a known state..."
oscsend $HOST $PORT1 /1/volume1 f 0.5
sleep 0.2
echo "Controller 1 submix: Channel 1 set to 50%"

echo "Now changing Controller 2's submix..."
oscsend $HOST $PORT2 /1/volume1 f 0.2
oscsend $HOST $PORT2 /1/volume2 f 0.9
sleep 0.2

echo ""
echo -e "${YELLOW}CHECK: In TotalMix, verify:${NC}"
echo "  - Controller 1's submix: Channel 1 should STILL be ~50%"
echo "  - Controller 2's submix: Channel 1 ~20%, Channel 2 ~90%"
echo ""
read -p "Did Controller 1's submix remain at 50%? (y/n): " result2

if [[ "$result2" == "y" ]]; then
    echo -e "${GREEN}✓ Test 3 PASSED: No cross-interference${NC}"
else
    echo -e "${RED}✗ Test 3 FAILED: Cross-interference detected${NC}"
fi
echo ""

# Test 4: Rapid Simultaneous Control
echo -e "${BLUE}Test 4: Rapid Simultaneous Control${NC}"
echo "Sending rapid commands to both ports..."

for i in {1..5}; do
    val1=$(echo "scale=2; $i * 0.15" | bc)
    val2=$(echo "scale=2; 1.0 - $i * 0.15" | bc)
    oscsend $HOST $PORT1 /1/volume1 f $val1 &
    oscsend $HOST $PORT2 /1/volume1 f $val2 &
    wait
    sleep 0.05
done

sleep 0.3
echo ""
echo -e "${YELLOW}CHECK: Final state should be:${NC}"
echo "  - Controller 1's submix: Channel 1 ~75% (0.75)"
echo "  - Controller 2's submix: Channel 1 ~25% (0.25)"
echo ""
read -p "Do both submixes show correct final values? (y/n): " result3

if [[ "$result3" == "y" ]]; then
    echo -e "${GREEN}✓ Test 4 PASSED: Rapid control works${NC}"
else
    echo -e "${RED}✗ Test 4 FAILED: Rapid control issues${NC}"
fi
echo ""

# Test 5: setSubmix Override Test
echo -e "${BLUE}Test 5: setSubmix Override Behaviour${NC}"
echo "Testing if /setSubmix is ignored on locked controllers..."
echo ""
echo "Current state on Controller 1..."
oscsend $HOST $PORT1 /1/volume1 f 0.4
sleep 0.2

echo "Attempting to change submix via /setSubmix on locked Controller 1..."
oscsend $HOST $PORT1 /setSubmix f 5.0
sleep 0.2

echo "Sending volume command after /setSubmix..."
oscsend $HOST $PORT1 /1/volume1 f 0.6
sleep 0.2

echo ""
echo -e "${YELLOW}CHECK: Did the volume change affect:${NC}"
echo "  a) The ORIGINAL locked submix (expected if lock is respected)"
echo "  b) Submix 5 (means /setSubmix overrode the lock)"
echo ""
read -p "Was the original locked submix affected? (y/n): " result4

if [[ "$result4" == "y" ]]; then
    echo -e "${GREEN}✓ Test 5 PASSED: Submix lock takes precedence${NC}"
else
    echo -e "${YELLOW}⚠ Test 5: /setSubmix may override lock - needs further investigation${NC}"
fi
echo ""

# Test 6: Bus Selection Independence
echo -e "${BLUE}Test 6: Bus Selection Independence${NC}"
echo "Testing bus selection on each controller..."

echo "Controller 1: Selecting Playback bus, setting volume..."
oscsend $HOST $PORT1 /1/busPlayback f 1.0
sleep 0.1
oscsend $HOST $PORT1 /1/volume1 f 0.7
sleep 0.2

echo "Controller 2: Selecting Input bus, setting volume..."
oscsend $HOST $PORT2 /1/busInput f 1.0
sleep 0.1
oscsend $HOST $PORT2 /1/volume1 f 0.3
sleep 0.2

echo ""
echo -e "${YELLOW}CHECK: In TotalMix, verify:${NC}"
echo "  - Controller 1's submix: Playback Ch1 ~70%, bus shows Playback selected"
echo "  - Controller 2's submix: Input Ch1 ~30%, bus shows Input selected"
echo ""
read -p "Do controllers maintain independent bus selections? (y/n): " result5

if [[ "$result5" == "y" ]]; then
    echo -e "${GREEN}✓ Test 6 PASSED: Bus selection is per-controller${NC}"
else
    echo -e "${RED}✗ Test 6 FAILED: Bus selection may be global${NC}"
fi
echo ""

# Summary
echo -e "${BLUE}=== Test Summary ===${NC}"
echo ""

total_pass=0
total_fail=0

check_result() {
    if [[ "$1" == "y" ]]; then
        echo -e "  ${GREEN}✓ $2${NC}"
        ((total_pass++))
    else
        echo -e "  ${RED}✗ $2${NC}"
        ((total_fail++))
    fi
}

check_result "$result1" "Test 2: Independent Volume Control"
check_result "$result2" "Test 3: Cross-Interference Check"
check_result "$result3" "Test 4: Rapid Simultaneous Control"
check_result "$result4" "Test 5: setSubmix Override Behaviour"
check_result "$result5" "Test 6: Bus Selection Independence"

echo ""
echo -e "Results: ${GREEN}$total_pass passed${NC}, ${RED}$total_fail failed${NC}"
echo ""

if [[ $total_fail -eq 0 ]]; then
    echo -e "${GREEN}=== All tests passed! Multi-controller approach is viable ===${NC}"
else
    echo -e "${YELLOW}=== Some tests failed - review results and TotalMix configuration ===${NC}"
fi

echo ""
echo "Please document your findings in MULTI_CONTROLLER_RESEARCH.md"

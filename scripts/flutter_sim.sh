#!/bin/bash
# =============================================================================
# Flutter iOS Simulator Manager for Tonic Sound
# =============================================================================
# Manages iOS simulators for Flutter projects with UDID-based targeting,
# persistent simulators, and instance registry for AI agent workflows.
#
# QUICK START:
#   ./scripts/flutter_sim.sh --list                     # Show all instances
#   ./scripts/flutter_sim.sh --get-udid 'Tonic_sound DEV #1'  # Get UDID for MCP
#   ./scripts/flutter_sim.sh --connect 'Tonic_sound DEV #1'   # Connect (FAST!)
#   ./scripts/flutter_sim.sh --auto-boot                # Create new instance
#   ./scripts/flutter_sim.sh --auto-boot --run          # Create and run app
#   ./scripts/flutter_sim.sh --cleanup                  # Remove old simulators
#
# NOTE: For audio testing, physical device is recommended. Simulator audio
#       may be choppy or unreliable for continuous playback testing.
# =============================================================================

set -euo pipefail

# Color codes
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# Defaults
PROJECT_NAME=""
ENVIRONMENT="dev"
DEVICE_ID=""
AUTO_BOOT_NEW=false
HEADLESS=false
INSTANCE_NAME=""
INSTANCE_NUM=0

# Management commands
CMD_LIST=false
CMD_CLEANUP=false
CMD_KILL=""
CMD_GET_UDID=""
CONNECT_NAME=""
SHOW_HELP=false
RUN_FLUTTER=false

# Instance registry - enables programmatic discovery
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
INSTANCE_REGISTRY="${PROJECT_ROOT}/logs/flutter_sim_instances.json"

# Bundle ID for MCP tools
BUNDLE_ID="com.neogridpoint.tonicsound"

# Detect project name from pubspec.yaml or directory
detect_project_name() {
    if [ -f "${PROJECT_ROOT}/pubspec.yaml" ]; then
        PROJECT_NAME=$(grep "^name:" "${PROJECT_ROOT}/pubspec.yaml" | head -1 | sed 's/name: *//' | tr -d '\r')
    elif [ -f "pubspec.yaml" ]; then
        PROJECT_NAME=$(grep "^name:" pubspec.yaml | head -1 | sed 's/name: *//' | tr -d '\r')
    fi
    if [ -z "$PROJECT_NAME" ]; then
        PROJECT_NAME=$(basename "$PROJECT_ROOT")
    fi
    # Capitalize first letter (macOS compatible)
    PROJECT_NAME=$(echo "$PROJECT_NAME" | awk '{print toupper(substr($0,1,1)) substr($0,2)}')
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --project)      PROJECT_NAME="$2"; shift 2 ;;
        --env)          ENVIRONMENT="$2"; shift 2 ;;
        --device)       DEVICE_ID="$2"; shift 2 ;;
        --auto-boot)    AUTO_BOOT_NEW=true; shift ;;
        --headless)     HEADLESS=true; shift ;;
        --list)         CMD_LIST=true; shift ;;
        --cleanup)      CMD_CLEANUP=true; shift ;;
        --kill)         CMD_KILL="$2"; shift 2 ;;
        --connect)      CONNECT_NAME="$2"; shift 2 ;;
        --get-udid)     CMD_GET_UDID="$2"; shift 2 ;;
        --run)          RUN_FLUTTER=true; shift ;;
        --help|-h)      SHOW_HELP=true; shift ;;
        *)              shift ;;
    esac
done

# Auto-detect project name if not specified
if [ -z "$PROJECT_NAME" ]; then
    detect_project_name
fi

if [[ $SHOW_HELP == true ]]; then
    cat << 'EOF'
Flutter iOS Simulator Manager for Tonic Sound

USAGE:
  ./scripts/flutter_sim.sh [options]

QUICK START:
  --list                    Show all project instances
  --get-udid NAME           Get UDID for a simulator (for MCP tools)
  --connect NAME            Connect to existing instance (FAST ~10s)
  --auto-boot               Create new simulator instance
  --cleanup                 Delete all stopped project simulators

OPTIONS:
  --project NAME            Project name (auto-detected from pubspec.yaml)
  --env ENV                 Environment: dev (default) or prod
  --device UDID             Use specific simulator by UDID
  --headless                Don't open Simulator.app GUI
  --run                     Run flutter after setup
  --kill NAME               Kill a specific instance

INSTANCE REGISTRY:
  All instances tracked in: logs/flutter_sim_instances.json
  Contains: name, udid, pid, project, environment

EXAMPLES:
  # Create new simulator and run the app
  ./scripts/flutter_sim.sh --auto-boot --run

  # List all simulators for this project
  ./scripts/flutter_sim.sh --list

  # Connect to existing simulator and run
  ./scripts/flutter_sim.sh --connect 'Tonic_sound DEV #1' --run

  # Get UDID for MCP tools
  ./scripts/flutter_sim.sh --get-udid 'Tonic_sound DEV #1'

  # Clean up old simulators
  ./scripts/flutter_sim.sh --cleanup

NOTE: For audio testing, physical device is strongly recommended.
      Simulator audio may be choppy or unreliable.
EOF
    exit 0
fi

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

print_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[OK]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
print_error()   { echo -e "${RED}[ERROR]${NC} $1"; }

# Generate unified instance name: "{Project} {ENV} #{N}"
generate_instance_name() {
    local env_upper=$(echo "$ENVIRONMENT" | tr '[:lower:]' '[:upper:]')
    local pattern="${PROJECT_NAME} ${env_upper} #"

    local existing_count
    existing_count=$(xcrun simctl list devices 2>/dev/null | grep -c "$pattern" 2>/dev/null) || existing_count=0
    [[ "$existing_count" =~ ^[0-9]+$ ]] || existing_count=0

    INSTANCE_NUM=$((existing_count + 1))
    INSTANCE_NAME="${PROJECT_NAME} ${env_upper} #${INSTANCE_NUM}"
}

# Ensure logs directory exists
ensure_logs_dir() {
    local logs_dir="${PROJECT_ROOT}/logs"
    [ -d "$logs_dir" ] || mkdir -p "$logs_dir"
}

# Registry operations
register_instance() {
    local name="$1" udid="$2" pid="$3" project="$4" env="$5"
    local started_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

    ensure_logs_dir
    [ -f "$INSTANCE_REGISTRY" ] || echo "" > "$INSTANCE_REGISTRY"

    local entry="{\"name\":\"$name\",\"udid\":\"$udid\",\"pid\":$pid,\"project\":\"$project\",\"environment\":\"$env\",\"bundle_id\":\"$BUNDLE_ID\",\"started_at\":\"$started_at\"}"
    echo "$entry" >> "$INSTANCE_REGISTRY"
}

unregister_instance() {
    local name="$1"
    [ -f "$INSTANCE_REGISTRY" ] && {
        grep -v "\"name\":\"$name\"" "$INSTANCE_REGISTRY" > "${INSTANCE_REGISTRY}.tmp" 2>/dev/null || true
        mv "${INSTANCE_REGISTRY}.tmp" "$INSTANCE_REGISTRY" 2>/dev/null || true
    }
}

# =============================================================================
# MANAGEMENT COMMANDS
# =============================================================================

# --get-udid NAME
if [ -n "$CMD_GET_UDID" ]; then
    sim_line=$(xcrun simctl list devices 2>/dev/null | grep "$CMD_GET_UDID" || true)
    if [ -n "$sim_line" ]; then
        echo "$sim_line" | grep -o '[A-F0-9-]\{36\}'
    else
        echo "ERROR: Simulator not found: $CMD_GET_UDID" >&2
        exit 1
    fi
    exit 0
fi

# --list
if [[ $CMD_LIST == true ]]; then
    echo ""
    echo -e "${PURPLE}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${PURPLE}║${NC}  📱 ${GREEN}Tonic Sound - Simulator Manager${NC}                     ${PURPLE}║${NC}"
    echo -e "${PURPLE}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""

    echo -e "${CYAN}Running Instances:${NC}"
    if [ -f "$INSTANCE_REGISTRY" ] && [ -s "$INSTANCE_REGISTRY" ]; then
        has_running=false
        while IFS= read -r line; do
            [ -z "$line" ] && continue
            name=$(echo "$line" | sed 's/.*"name":"\([^"]*\)".*/\1/')
            udid=$(echo "$line" | sed 's/.*"udid":"\([^"]*\)".*/\1/')
            pid=$(echo "$line" | sed 's/.*"pid":\([0-9]*\).*/\1/')

            if kill -0 "$pid" 2>/dev/null; then
                has_running=true
                echo -e "  ${GREEN}●${NC} $name"
                echo -e "    UDID: $udid | PID: $pid"
            fi
        done < "$INSTANCE_REGISTRY"
        if [ "$has_running" = false ]; then
            echo -e "  ${YELLOW}(none)${NC}"
        fi
    else
        echo -e "  ${YELLOW}(none)${NC}"
    fi
    echo ""

    echo -e "${CYAN}Available Simulators (${PROJECT_NAME}):${NC}"
    project_sims=$(xcrun simctl list devices 2>/dev/null | grep "$PROJECT_NAME" || true)
    if [ -n "$project_sims" ]; then
        while IFS= read -r line; do
            name=$(echo "$line" | sed 's/^ *//' | cut -d'(' -f1 | sed 's/ *$//')
            udid=$(echo "$line" | grep -o '[A-F0-9-]\{36\}')
            state=$(echo "$line" | grep -o '(Booted)\|(Shutdown)' | tr -d '()')

            if [ "$state" = "Booted" ]; then
                echo -e "  ${GREEN}●${NC} $name ${GREEN}(Booted)${NC}"
            else
                echo -e "  ${YELLOW}○${NC} $name ${YELLOW}(Shutdown)${NC}"
            fi
            echo -e "    UDID: $udid"
        done <<< "$project_sims"
    else
        echo -e "  ${YELLOW}(none - use --auto-boot to create)${NC}"
    fi
    echo ""
    echo -e "${CYAN}Bundle ID:${NC} $BUNDLE_ID"
    echo -e "${CYAN}Registry:${NC} $INSTANCE_REGISTRY"
    echo ""
    exit 0
fi

# --cleanup
if [[ $CMD_CLEANUP == true ]]; then
    echo -e "${PURPLE}Cleaning up ${PROJECT_NAME} simulators...${NC}"

    project_sims=$(xcrun simctl list devices 2>/dev/null | grep "$PROJECT_NAME" || true)
    deleted=0 skipped=0

    if [ -n "$project_sims" ]; then
        while IFS= read -r line; do
            name=$(echo "$line" | sed 's/^ *//' | cut -d'(' -f1 | sed 's/ *$//')
            udid=$(echo "$line" | grep -o '[A-F0-9-]\{36\}')
            state=$(echo "$line" | grep -o '(Booted)\|(Shutdown)' | tr -d '()')

            if [ "$state" = "Shutdown" ]; then
                echo -e "  ${RED}✗${NC} Deleting: $name"
                xcrun simctl delete "$udid" 2>/dev/null || true
                ((deleted++))
            else
                echo -e "  ${YELLOW}⊘${NC} Skipping (booted): $name"
                ((skipped++))
            fi
        done <<< "$project_sims"
    fi

    echo -e "${GREEN}Deleted:${NC} $deleted | ${YELLOW}Skipped:${NC} $skipped"
    [ -f "$INSTANCE_REGISTRY" ] && rm -f "$INSTANCE_REGISTRY"
    exit 0
fi

# --kill NAME
if [ -n "$CMD_KILL" ]; then
    echo -e "${PURPLE}Killing: $CMD_KILL${NC}"

    if [ -f "$INSTANCE_REGISTRY" ]; then
        instance_line=$(grep "\"name\":\"$CMD_KILL\"" "$INSTANCE_REGISTRY" 2>/dev/null || true)
        if [ -n "$instance_line" ]; then
            pid=$(echo "$instance_line" | sed 's/.*"pid":\([0-9]*\).*/\1/')
            udid=$(echo "$instance_line" | sed 's/.*"udid":"\([^"]*\)".*/\1/')

            kill "$pid" 2>/dev/null && echo -e "${GREEN}✓${NC} Killed PID $pid"
            xcrun simctl shutdown "$udid" 2>/dev/null || true
            unregister_instance "$CMD_KILL"
            exit 0
        fi
    fi

    sim_line=$(xcrun simctl list devices 2>/dev/null | grep "$CMD_KILL" || true)
    if [ -n "$sim_line" ]; then
        udid=$(echo "$sim_line" | grep -o '[A-F0-9-]\{36\}')
        xcrun simctl shutdown "$udid" 2>/dev/null || true
        echo -e "${GREEN}✓${NC} Shutdown: $CMD_KILL"
    else
        echo -e "${RED}✗${NC} Not found: $CMD_KILL"
    fi
    exit 0
fi

# --connect NAME
if [ -n "$CONNECT_NAME" ]; then
    print_info "Connecting to: $CONNECT_NAME"

    sim_line=$(xcrun simctl list devices 2>/dev/null | grep "$CONNECT_NAME" || true)
    if [ -n "$sim_line" ]; then
        DEVICE_ID=$(echo "$sim_line" | grep -o '[A-F0-9-]\{36\}')
        state=$(echo "$sim_line" | grep -o '(Booted)\|(Shutdown)' | tr -d '()')

        INSTANCE_NUM=$(echo "$CONNECT_NAME" | grep -o '#[0-9]*' | tr -d '#')
        INSTANCE_NAME="$CONNECT_NAME"

        if [ "$state" = "Shutdown" ]; then
            print_info "Booting simulator..."
            xcrun simctl boot "$DEVICE_ID"
            sleep 3
        fi

        if [[ $HEADLESS == false ]]; then
            open -a Simulator
        fi

        print_success "Connected: $DEVICE_ID"
    else
        print_error "Not found: $CONNECT_NAME"
        exit 1
    fi
fi

# =============================================================================
# SIMULATOR SETUP
# =============================================================================

if [ -n "$DEVICE_ID" ]; then
    # Use specified device
    AVAILABLE_DEVICE_ID="$DEVICE_ID"

    if ! xcrun simctl list devices | grep -q "$AVAILABLE_DEVICE_ID"; then
        print_error "Device not found: $AVAILABLE_DEVICE_ID"
        exit 1
    fi

    DEVICE_STATE=$(xcrun simctl list devices | grep "$AVAILABLE_DEVICE_ID" | grep -o "(Booted)\|(Shutdown)")
    if [[ "$DEVICE_STATE" == "(Shutdown)" ]]; then
        print_info "Booting device..."
        xcrun simctl boot "$AVAILABLE_DEVICE_ID"
        sleep 3
    fi

elif [[ $AUTO_BOOT_NEW == true ]]; then
    # Create new simulator - prefer iPhone 16 Pro, fallback to older devices
    generate_instance_name
    print_info "Creating: $INSTANCE_NAME"

    # Try iPhone 16 Pro first (best for testing), then fallbacks
    DEVICE_TYPE=$(xcrun simctl list devicetypes | grep "iPhone 16 Pro" | grep -v "Max" | head -1 | sed 's/.*(\(.*\))/\1/')
    [ -z "$DEVICE_TYPE" ] && DEVICE_TYPE=$(xcrun simctl list devicetypes | grep "iPhone 16" | grep -v "Plus" | head -1 | sed 's/.*(\(.*\))/\1/')
    [ -z "$DEVICE_TYPE" ] && DEVICE_TYPE=$(xcrun simctl list devicetypes | grep "iPhone 15 Pro" | grep -v "Max" | head -1 | sed 's/.*(\(.*\))/\1/')
    [ -z "$DEVICE_TYPE" ] && DEVICE_TYPE=$(xcrun simctl list devicetypes | grep "iPhone 15" | head -1 | sed 's/.*(\(.*\))/\1/')
    [ -z "$DEVICE_TYPE" ] && DEVICE_TYPE=$(xcrun simctl list devicetypes | grep "iPhone" | grep -v "SE" | tail -1 | sed 's/.*(\(.*\))/\1/')

    RUNTIME=$(xcrun simctl list runtimes | grep "iOS" | tail -1 | sed 's/.* - //')

    print_info "Device type: $DEVICE_TYPE"
    print_info "Runtime: $RUNTIME"

    AVAILABLE_DEVICE_ID=$(xcrun simctl create "$INSTANCE_NAME" "$DEVICE_TYPE" "$RUNTIME")

    if [ $? -ne 0 ] || [ -z "$AVAILABLE_DEVICE_ID" ]; then
        print_error "Failed to create simulator"
        exit 1
    fi

    print_success "Created: $AVAILABLE_DEVICE_ID"
    xcrun simctl boot "$AVAILABLE_DEVICE_ID"
    sleep 2

    if [[ $HEADLESS == false ]]; then
        open -a Simulator
    fi

elif [ -z "$CONNECT_NAME" ]; then
    # Find any booted simulator or boot one
    AVAILABLE_DEVICE_ID=$(xcrun simctl list devices | grep "(Booted)" | grep "iPhone" | head -1 | grep -o '[A-F0-9-]\{36\}')

    if [ -z "$AVAILABLE_DEVICE_ID" ]; then
        # Look for project-specific simulators first
        project_sim=$(xcrun simctl list devices | grep "$PROJECT_NAME" | grep "(Shutdown)" | head -1 | grep -o '[A-F0-9-]\{36\}')
        if [ -n "$project_sim" ]; then
            AVAILABLE_DEVICE_ID="$project_sim"
        else
            AVAILABLE_DEVICE_ID=$(xcrun simctl list devices | grep "iPhone" | grep "(Shutdown)" | head -1 | grep -o '[A-F0-9-]\{36\}')
        fi

        if [ -n "$AVAILABLE_DEVICE_ID" ]; then
            print_info "Booting simulator..."
            xcrun simctl boot "$AVAILABLE_DEVICE_ID"
            sleep 3
            if [[ $HEADLESS == false ]]; then
                open -a Simulator
            fi
        fi
    fi

    if [ -z "$AVAILABLE_DEVICE_ID" ]; then
        print_error "No iOS simulators found. Use --auto-boot to create one."
        exit 1
    fi
fi

# =============================================================================
# OUTPUT
# =============================================================================

[ -z "$INSTANCE_NAME" ] && generate_instance_name

echo ""
echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "📱 ${GREEN}$INSTANCE_NAME${NC}"
echo -e "🔑 UDID: ${CYAN}$AVAILABLE_DEVICE_ID${NC}"
echo -e "📦 Bundle: ${CYAN}$BUNDLE_ID${NC}"
echo -e "📋 For MCP: udid=\"$AVAILABLE_DEVICE_ID\""
echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Register instance
register_instance "$INSTANCE_NAME" "$AVAILABLE_DEVICE_ID" "$$" "$PROJECT_NAME" "$ENVIRONMENT"

# Run flutter if requested
if [[ $RUN_FLUTTER == true ]]; then
    print_info "Running: flutter run --device-id=$AVAILABLE_DEVICE_ID"
    echo ""
    cd "$PROJECT_ROOT"
    flutter run --debug --device-id="$AVAILABLE_DEVICE_ID"
fi

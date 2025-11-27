#!/bin/bash

# mDNS Network Scanner
# Scans for all mDNS/Bonjour services on the local network
# Works on macOS using dns-sd

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# Configuration
SCAN_TIMEOUT=2
OUTPUT_FILE=""
VERBOSE=false
BATCH_SIZE=10  # Number of services to scan in parallel per batch
GENERATE_AVAHI=false  # Whether to generate Avahi config files
AVAHI_OUTPUT_DIR=""  # Directory to save Avahi config files

# Cache for lookup results to avoid redundant queries
CACHE_DIR=""

# Common service types to scan
SERVICE_TYPES=(
    "_hap._tcp"           # HomeKit
    "_airplay._tcp"       # AirPlay
    "_raop._tcp"          # AirTunes
    "_smb._tcp"           # Samba/SMB
    "_afpovertcp._tcp"    # Apple File Protocol
    "_ssh._tcp"           # SSH
    "_sftp-ssh._tcp"      # SFTP
    "_http._tcp"          # HTTP
    "_https._tcp"         # HTTPS
    "_printer._tcp"       # Printers
    "_ipp._tcp"           # Internet Printing Protocol
    "_scanner._tcp"       # Scanners
    "_daap._tcp"          # iTunes/Music Sharing
    "_home-sharing._tcp"  # Apple Home Sharing
    "_homekit._tcp"       # HomeKit (alternative)
    "_companion-link._tcp" # Apple TV Companion
    "_sleep-proxy._udp"   # Sleep Proxy
    "_device-info._tcp"   # Device Info
    "_workstation._tcp"   # Workstation
    "_rdlink._tcp"        # Remote Disc
    "_net-assistant._tcp" # Apple Remote Desktop
    "_rfb._tcp"           # VNC
    "_nfs._tcp"           # NFS
    "_ftp._tcp"           # FTP
    "_webdav._tcp"        # WebDAV
    "_googlecast._tcp"    # Chromecast
    "_spotify-connect._tcp" # Spotify Connect
    "_sonos._tcp"         # Sonos
    "_homebridge._tcp"    # Homebridge
)

# Temporary directory for storing scan results
TEMP_DIR=$(mktemp -d)
CACHE_DIR="$TEMP_DIR/cache"
mkdir -p "$CACHE_DIR"
trap "rm -rf $TEMP_DIR" EXIT

# Function to print usage
usage() {
    echo -e "${BOLD}mDNS Network Scanner${NC}"
    echo ""
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo -e "${BOLD}OPTIONS:${NC}"
    echo "    -a, --avahi-files       Generate Avahi config files in current directory"
    echo "    -d DIRECTORY            Save Avahi config files to specified directory"
    echo "    -o FILE                 Save scan output to FILE"
    echo "    -t SECONDS              Scan timeout per service (default: 2)"
    echo "    -b NUMBER               Batch size for parallel scanning (default: 10)"
    echo "    -v                      Verbose mode (show debug info)"
    echo "    -h                      Show this help message"
    echo ""
    echo -e "${BOLD}MODES:${NC}"
    echo "    No parameters           Scan and display results only"
    echo "    -a or --avahi-files     Scan, display results, print and create Avahi config files"
    echo "    -d DIRECTORY            Scan, display results, and save Avahi config files to directory"
    echo ""
    echo -e "${BOLD}EXAMPLES:${NC}"
    echo "    $0                          # Scan and display results"
    echo "    $0 -a                       # Scan and generate Avahi config files in current directory"
    echo "    $0 --avahi-files            # Same as -a"
    echo "    $0 -d /tmp/avahi            # Scan and save Avahi configs to /tmp/avahi"
    echo "    $0 -a -o scan.txt -v        # Generate Avahi files, save output, verbose mode"
    echo "    $0 -t 10 -b 20              # Custom timeout and batch size"
    echo ""
    exit 0
}

# Parse command line arguments
while [ $# -gt 0 ]; do
    case "$1" in
        -a|--avahi-files)
            GENERATE_AVAHI=true
            AVAHI_OUTPUT_DIR="."
            shift
            ;;
        -d)
            GENERATE_AVAHI=true
            if [ -z "$2" ] || [[ "$2" == -* ]]; then
                echo -e "${RED}Error: -d requires a directory path${NC}" >&2
                usage
            fi
            AVAHI_OUTPUT_DIR="$2"
            shift 2
            ;;
        -o)
            if [ -z "$2" ] || [[ "$2" == -* ]]; then
                echo -e "${RED}Error: -o requires a file path${NC}" >&2
                usage
            fi
            OUTPUT_FILE="$2"
            shift 2
            ;;
        -t)
            if [ -z "$2" ] || [[ "$2" == -* ]]; then
                echo -e "${RED}Error: -t requires a number${NC}" >&2
                usage
            fi
            SCAN_TIMEOUT="$2"
            shift 2
            ;;
        -b)
            if [ -z "$2" ] || [[ "$2" == -* ]]; then
                echo -e "${RED}Error: -b requires a number${NC}" >&2
                usage
            fi
            BATCH_SIZE="$2"
            shift 2
            ;;
        -v)
            VERBOSE=true
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo -e "${RED}Error: Unknown option: $1${NC}" >&2
            usage
            ;;
    esac
done

# Function to print section headers
print_header() {
    local text="$1"
    echo -e "\n${BOLD}${BLUE}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}${BLUE}  $text${NC}"
    echo -e "${BOLD}${BLUE}═══════════════════════════════════════════════════════════════${NC}\n"
}

# Function to convert service type to human-readable name
get_service_name() {
    local service_type="$1"
    
    case "$service_type" in
        "_hap._tcp") echo "HomeKit" ;;
        "_airplay._tcp") echo "AirPlay" ;;
        "_raop._tcp") echo "AirTunes" ;;
        "_smb._tcp") echo "Samba/SMB" ;;
        "_afpovertcp._tcp") echo "Apple File Protocol" ;;
        "_ssh._tcp") echo "SSH" ;;
        "_sftp-ssh._tcp") echo "SFTP" ;;
        "_http._tcp") echo "HTTP" ;;
        "_https._tcp") echo "HTTPS" ;;
        "_printer._tcp") echo "Printers" ;;
        "_ipp._tcp") echo "Internet Printing Protocol" ;;
        "_scanner._tcp") echo "Scanners" ;;
        "_daap._tcp") echo "iTunes/Music Sharing" ;;
        "_home-sharing._tcp") echo "Apple Home Sharing" ;;
        "_homekit._tcp") echo "HomeKit" ;;
        "_companion-link._tcp") echo "Apple TV Companion" ;;
        "_sleep-proxy._udp") echo "Sleep Proxy" ;;
        "_device-info._tcp") echo "Device Info" ;;
        "_workstation._tcp") echo "Workstation" ;;
        "_rdlink._tcp") echo "Remote Disc" ;;
        "_net-assistant._tcp") echo "Apple Remote Desktop" ;;
        "_rfb._tcp") echo "VNC" ;;
        "_nfs._tcp") echo "NFS" ;;
        "_ftp._tcp") echo "FTP" ;;
        "_webdav._tcp") echo "WebDAV" ;;
        "_googlecast._tcp") echo "Chromecast" ;;
        "_spotify-connect._tcp") echo "Spotify Connect" ;;
        "_sonos._tcp") echo "Sonos" ;;
        "_homebridge._tcp") echo "Homebridge" ;;
        *) 
            # For unknown services, make a readable name from the service type
            echo "$service_type" | sed 's/^_//' | sed 's/\._.*$//' | sed 's/-/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2));}1'
            ;;
    esac
}

# Function to print service type header
print_service_header() {
    local service_type="$1"
    local counter="$2"
    local friendly_name=$(get_service_name "$service_type")
    echo -e "\n${BOLD}${CYAN}▶ Scanning: ${friendly_name}${NC} ${counter} ${MAGENTA}[${service_type}]${NC}"
}

# Function to log verbose messages
log_verbose() {
    if [ "$VERBOSE" = true ]; then
        echo -e "${YELLOW}[DEBUG]${NC} $1" >&2
    fi
}

# Function to discover service types
discover_service_types() {
    log_verbose "Discovering all available service types for ${SCAN_TIMEOUT} seconds..."
    local temp_file="$TEMP_DIR/service_types.txt"
    
    # Run dns-sd in background
    dns-sd -B _services._dns-sd._udp local. > "$temp_file.raw" 2>&1 &
    local pid=$!
    
    # Wait for scan timeout
    sleep $SCAN_TIMEOUT
    
    # Kill the process
    kill $pid 2>/dev/null || true
    wait $pid 2>/dev/null || true
    
    # Process output
    grep -v "^DATE" "$temp_file.raw" 2>/dev/null | \
        grep -v "^Timestamp" | \
        grep "Add" | \
        awk '{print $7}' | \
        sort -u > "$temp_file" 2>/dev/null || true
    
    if [ -s "$temp_file" ]; then
        log_verbose "Found $(wc -l < "$temp_file" | tr -d ' ') service types"
        cat "$temp_file"
    fi
}

# Function to browse for services
browse_service() {
    local service_type="$1"
    local temp_file="$TEMP_DIR/${service_type}.browse"
    
    log_verbose "Browsing $service_type for ${SCAN_TIMEOUT} seconds..."
    
    # Run dns-sd in background and capture its PID
    dns-sd -B "$service_type" local. > "$temp_file.raw" 2>&1 &
    local pid=$!
    
    # Wait for scan timeout
    sleep $SCAN_TIMEOUT
    
    # Kill the dns-sd process
    kill $pid 2>/dev/null || true
    wait $pid 2>/dev/null || true
    
    # Process the output
    grep "Add" "$temp_file.raw" 2>/dev/null | \
        awk '{for(i=7;i<=NF;i++) printf "%s ", $i; print ""}' | \
        sed 's/ $//' > "$temp_file" || true
    
    if [ -s "$temp_file" ]; then
        cat "$temp_file"
    fi
}

# Function to lookup service details with dynamic timeout
lookup_service() {
    local service_name="$1"
    local service_type="$2"
    local cache_key="${service_name//[^a-zA-Z0-9]/_}_${service_type//[^a-zA-Z0-9]/_}"
    local cache_file="$CACHE_DIR/${cache_key}.cache"
    
    # Check cache first
    if [ -f "$cache_file" ]; then
        cat "$cache_file"
        return
    fi
    
    local temp_file="$TEMP_DIR/lookup_${cache_key}.txt"
    
    log_verbose "Looking up details for: $service_name"
    
    # Run dns-sd in background
    dns-sd -L "$service_name" "$service_type" local. > "$temp_file" 2>&1 &
    local pid=$!
    
    # Poll for results with early termination (max 5s)
    local elapsed=0
    local max_wait=5
    while [ $elapsed -lt $max_wait ]; do
        sleep 0.2
        elapsed=$((elapsed + 1))
        
        # Check if we have a result
        if grep -q "can be reached at" "$temp_file" 2>/dev/null; then
            break
        fi
        
        # Check if process is still running
        if ! kill -0 $pid 2>/dev/null; then
            break
        fi
    done
    
    # Kill the process
    kill $pid 2>/dev/null || true
    wait $pid 2>/dev/null || true
    
    # Extract hostname and port from "can be reached at hostname:port" line
    local line=$(grep "can be reached at" "$temp_file" 2>/dev/null | head -1)
    
    local result
    if [ -z "$line" ]; then
        result="unknown|unknown"
    else
        # Extract the part after "can be reached at"
        local hostport=$(echo "$line" | sed 's/.*can be reached at //' | awk '{print $1}')
        
        # Split hostname and port
        local hostname=$(echo "$hostport" | sed 's/:[0-9]*$//')
        local port=$(echo "$hostport" | grep -o ':[0-9]*' | sed 's/://')
        
        # If port is empty, set to unknown
        if [ -z "$port" ]; then
            port="unknown"
        fi
        
        # If hostname is empty, set to unknown
        if [ -z "$hostname" ]; then
            hostname="unknown"
        fi
        
        result="$hostname|$port"
    fi
    
    # Cache the result
    echo "$result" > "$cache_file"
    echo "$result"
}

# Function to resolve IP address with dynamic timeout
resolve_ip() {
    local hostname="$1"
    
    if [ "$hostname" = "unknown" ]; then
        echo "unknown"
        return
    fi
    
    local cache_key="${hostname//[^a-zA-Z0-9]/_}"
    local cache_file="$CACHE_DIR/ip_${cache_key}.cache"
    
    # Check cache first
    if [ -f "$cache_file" ]; then
        cat "$cache_file"
        return
    fi
    
    log_verbose "Resolving IP for: $hostname"
    
    # Run dns-sd in background
    local temp_file="$TEMP_DIR/resolve_${cache_key}.txt"
    dns-sd -G v4 "$hostname" > "$temp_file" 2>&1 &
    local pid=$!
    
    # Poll for results with early termination (max 3s)
    local elapsed=0
    local max_wait=15  # 15 * 0.2s = 3s
    while [ $elapsed -lt $max_wait ]; do
        sleep 0.2
        elapsed=$((elapsed + 1))
        
        # Check if we have a result
        if grep -q "Add" "$temp_file" 2>/dev/null; then
            break
        fi
        
        # Check if process is still running
        if ! kill -0 $pid 2>/dev/null; then
            break
        fi
    done
    
    # Kill the process
    kill $pid 2>/dev/null || true
    wait $pid 2>/dev/null || true
    
    local ip=$(grep -v "^DATE" "$temp_file" 2>/dev/null | \
        grep -v "^Timestamp" | \
        grep "Add" | \
        grep -v "127.0.0.1" | \
        awk '{print $6}' | \
        head -1 || echo "unknown")
    
    # Cache the result
    echo "$ip" > "$cache_file"
    echo "$ip"
}

# Function to format and display results
display_results() {
    local service_type="$1"
    local devices_file="$2"
    
    if [ ! -s "$devices_file" ]; then
        echo -e "  ${YELLOW}No devices found${NC}"
        return
    fi
    
    # Process each device sequentially (lookup uses cache, so duplicates are fast)
    local count=0
    while IFS= read -r device_name; do
        ((count++))
        
        # Get details (uses cache if available)
        local details=$(lookup_service "$device_name" "$service_type")
        local hostname=$(echo "$details" | cut -d'|' -f1)
        local port=$(echo "$details" | cut -d'|' -f2)
        
        # Resolve IP (uses cache if available)
        local ip=$(resolve_ip "$hostname")
        
        # Display results
        echo -e "\n  ${BOLD}${GREEN}Device #$count: ${device_name}${NC}"
        echo -e "  ${MAGENTA}├─${NC} Service Type: ${service_type}"
        echo -e "  ${MAGENTA}├─${NC} Hostname: ${hostname}"
        echo -e "  ${MAGENTA}├─${NC} Port: ${port}"
        echo -e "  ${MAGENTA}└─${NC} IP Address: ${ip}"
        
        # Store for summary
        echo "${device_name}|$service_type|${hostname}|${port}|$ip" >> "$TEMP_DIR/all_devices.txt"
    done < "$devices_file"
}

# Function to create summary
create_summary() {
    local summary_file="$TEMP_DIR/all_devices.txt"
    
    if [ ! -s "$summary_file" ]; then
        return
    fi
    
    print_header "SCAN SUMMARY"
    
    local total_devices=$(wc -l < "$summary_file" | tr -d ' ')
    echo -e "${BOLD}Total Devices Found: ${total_devices}${NC}\n"
    
    # Only show Avahi configuration if requested
    if [ "$GENERATE_AVAHI" = true ]; then
        echo -e "${BOLD}${CYAN}Avahi Configuration:${NC}\n"
        
        # Group by hostname for avahi/hosts
        echo -e "${BOLD}Add to /etc/avahi/hosts:${NC}"
        echo -e "${YELLOW}─────────────────────────────────────────────${NC}"
        awk -F'|' '{if ($5 != "unknown" && $3 != "unknown") print $5 " " $3}' "$summary_file" | \
            sort -u | \
            while read -r line; do
                echo "  $line"
            done
        
        # Service files
        echo -e "\n${BOLD}Avahi Service Files:${NC}"
        echo -e "${YELLOW}─────────────────────────────────────────────${NC}"
        
        awk -F'|' '{print $3}' "$summary_file" | sort -u | while read -r hostname; do
            if [ "$hostname" = "unknown" ]; then
                continue
            fi
            
            local safe_name=$(echo "$hostname" | sed 's/.local$//' | sed 's/[^a-zA-Z0-9-]/-/g')
            echo -e "\n  ${BOLD}File: ${safe_name}.service${NC}"
            echo "  ─────────────────────────────────────────────"
            
            echo '  <?xml version="1.0" standalone='"'"'no'"'"'?>'
            echo '  <!DOCTYPE service-group SYSTEM "avahi-service.dtd">'
            echo '  <service-group>'
            
            # Get device name
            local device_name=$(grep "|$hostname|" "$summary_file" | head -1 | cut -d'|' -f1)
            echo "    <name>${device_name}</name>"
            
            # Add all services for this hostname
            grep "|$hostname|" "$summary_file" | while IFS='|' read -r name service host port ip; do
                echo "    <service>"
                echo "      <type>${service}</type>"
                echo "      <host-name>${host}</host-name>"
                echo "      <port>${port}</port>"
                echo "    </service>"
            done
            
            echo '  </service-group>'
        done
    fi
}

# Function to create Avahi configuration files
create_avahi_files() {
    local summary_file="$TEMP_DIR/all_devices.txt"
    
    if [ ! -s "$summary_file" ]; then
        echo -e "${YELLOW}No devices found, skipping Avahi file creation${NC}"
        return
    fi
    
    # Create output directory if it doesn't exist
    if [ ! -d "$AVAHI_OUTPUT_DIR" ]; then
        log_verbose "Creating directory: $AVAHI_OUTPUT_DIR"
        mkdir -p "$AVAHI_OUTPUT_DIR" || {
            echo -e "${RED}Error: Failed to create directory $AVAHI_OUTPUT_DIR${NC}" >&2
            return 1
        }
    fi
    
    print_header "CREATING AVAHI FILES"
    
    echo -e "${BOLD}Output directory: ${AVAHI_OUTPUT_DIR}${NC}\n"
    
    # Create hosts file
    local hosts_file="$AVAHI_OUTPUT_DIR/avahi-hosts"
    echo -e "${CYAN}Creating hosts file: ${hosts_file}${NC}"
    {
        echo "# Avahi hosts file"
        echo "# Generated: $(date)"
        echo "# Add these entries to /etc/avahi/hosts"
        echo ""
        awk -F'|' '{if ($5 != "unknown" && $3 != "unknown") print $5 " " $3}' "$summary_file" | sort -u
    } > "$hosts_file"
    echo -e "  ${GREEN}✓ Created: $hosts_file${NC}"
    
    # Create service files
    echo -e "\n${CYAN}Creating service files:${NC}"
    local file_count=0
    
    awk -F'|' '{print $3}' "$summary_file" | sort -u | while read -r hostname; do
        if [ "$hostname" = "unknown" ]; then
            continue
        fi
        
        local safe_name=$(echo "$hostname" | sed 's/.local$//' | sed 's/[^a-zA-Z0-9-]/-/g')
        local service_file="$AVAHI_OUTPUT_DIR/${safe_name}.service"
        
        {
            echo '<?xml version="1.0" standalone='"'"'no'"'"'?>'
            echo '<!DOCTYPE service-group SYSTEM "avahi-service.dtd">'
            echo '<service-group>'
            
            # Get device name
            local device_name=$(grep "|$hostname|" "$summary_file" | head -1 | cut -d'|' -f1)
            echo "  <name>${device_name}</name>"
            
            # Add all services for this hostname
            grep "|$hostname|" "$summary_file" | while IFS='|' read -r name service host port ip; do
                echo "  <service>"
                echo "    <type>${service}</type>"
                echo "    <host-name>${host}</host-name>"
                echo "    <port>${port}</port>"
                echo "  </service>"
            done
            
            echo '</service-group>'
        } > "$service_file"
        
        echo -e "  ${GREEN}✓ Created: $service_file${NC}"
        ((file_count++))
    done
    
    echo -e "\n${BOLD}${GREEN}✓ Created $file_count service file(s) and 1 hosts file${NC}"
    echo -e "${BOLD}Files saved to: ${AVAHI_OUTPUT_DIR}${NC}\n"
}

# Main scanning function
main() {
    clear
    
    print_header "mDNS/Bonjour Network Scanner"
    
    echo -e "${BOLD}Scan Configuration:${NC}"
    echo "  • Timeout per service: ${SCAN_TIMEOUT}s"
    echo "  • Batch size: ${BATCH_SIZE} services in parallel"
    echo "  • Verbose mode: $VERBOSE"
    [ -n "$OUTPUT_FILE" ] && echo "  • Output file: $OUTPUT_FILE"
    
    print_header "SCANNING NETWORK"
    
    # First discover all available service types
    echo -e "${CYAN}Step 1: Discovering all service types on network...${NC}\n"
    local discovered_types="$TEMP_DIR/discovered_types.txt"
    discover_service_types > "$discovered_types"
    
    # Combine predefined and discovered types
    local all_types="$TEMP_DIR/all_types.txt"
    {
        printf '%s\n' "${SERVICE_TYPES[@]}"
        cat "$discovered_types"
    } | sort -u > "$all_types"
    
    local total_types=$(wc -l < "$all_types" | tr -d ' ')
    echo -e "${GREEN}Found ${total_types} unique service types to scan${NC}\n"
    
    echo -e "${CYAN}Step 2: Scanning service types in batches of ${BATCH_SIZE}...${NC}\n"
    
    # Read all service types into array
    local -a all_service_types
    while IFS= read -r service_type; do
        all_service_types+=("$service_type")
    done < "$all_types"
    
    local current=0
    local batch_start=0
    local batch_end=0
    
    # Process services in batches
    while [ $batch_start -lt $total_types ]; do
        batch_end=$((batch_start + BATCH_SIZE))
        if [ $batch_end -gt $total_types ]; then
            batch_end=$total_types
        fi
        
        local batch_num=$((batch_start / BATCH_SIZE + 1))
        local total_batches=$(((total_types + BATCH_SIZE - 1) / BATCH_SIZE))
        echo -e "${YELLOW}Batch $batch_num/$total_batches: Scanning ${BATCH_SIZE} services in parallel (${SCAN_TIMEOUT}s)...${NC}"
        
        # Start batch of service browsing in parallel
        local -a browse_pids=()
        local -a batch_services=()
        local -a batch_files=()
        
        for ((i=batch_start; i<batch_end; i++)); do
            local service_type="${all_service_types[$i]}"
            local devices_file="$TEMP_DIR/${service_type}.devices"
            
            batch_services+=("$service_type")
            batch_files+=("$devices_file")
            
            browse_service "$service_type" > "$devices_file" &
            browse_pids+=($!)
        done
        
        # Wait for this batch to complete
        for pid in "${browse_pids[@]}"; do
            wait $pid 2>/dev/null || true
        done
        
        # Display results for this batch immediately
        for ((i=0; i<${#batch_services[@]}; i++)); do
            ((current++))
            print_service_header "${batch_services[$i]}" "($current/$total_types)"
            display_results "${batch_services[$i]}" "${batch_files[$i]}"
        done
        
        batch_start=$batch_end
    done
    
    echo -e "\n${GREEN}✓ All scans complete!${NC}\n"
    
    # Create summary
    create_summary
    
    # Create Avahi configuration files if requested
    if [ "$GENERATE_AVAHI" = true ]; then
        create_avahi_files
    fi
    
    # Save to file if requested (using cached results)
    if [ -n "$OUTPUT_FILE" ]; then
        print_header "SAVING RESULTS"
        
        {
            echo "mDNS Network Scan Results"
            echo "Generated: $(date)"
            echo "========================================"
            echo ""
            
            # Use cached results from all_devices.txt
            if [ -s "$TEMP_DIR/all_devices.txt" ]; then
                local current_service=""
                local count=0
                
                while IFS='|' read -r device_name service_type hostname port ip; do
                    # Print service header when it changes
                    if [ "$service_type" != "$current_service" ]; then
                        if [ -n "$current_service" ]; then
                            echo ""
                        fi
                        echo "Service Type: $service_type"
                        echo "----------------------------------------"
                        current_service="$service_type"
                        count=0
                    fi
                    
                    ((count++))
                    echo ""
                    echo "Device #$count: $device_name"
                    echo "  Hostname: $hostname"
                    echo "  Port: $port"
                    echo "  IP: $ip"
                done < <(sort -t'|' -k2 "$TEMP_DIR/all_devices.txt")
            fi
            
            echo ""
            echo "========================================"
            echo "AVAHI CONFIGURATION"
            echo "========================================"
            echo ""
            
            if [ -s "$TEMP_DIR/all_devices.txt" ]; then
                echo "/etc/avahi/hosts entries:"
                echo "----------------------------------------"
                awk -F'|' '{if ($5 != "unknown" && $3 != "unknown") print $5 " " $3}' "$TEMP_DIR/all_devices.txt" | sort -u
                echo ""
            fi
            
        } > "$OUTPUT_FILE"
        
        echo -e "${GREEN}✓ Results saved to: ${OUTPUT_FILE}${NC}"
    fi
    
    print_header "SCAN COMPLETE"
    
    echo -e "${GREEN}✓ Scan finished successfully${NC}\n"
}

# Run main function
main
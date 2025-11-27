# mDNS Network Scanner

A powerful Bash script for discovering and cataloging all mDNS/Bonjour services on your local network. Scans for devices like printers, smart home devices, media servers, network shares, and more.

## What is it for?

This script helps you:

- **Discover all network devices** advertising mDNS/Bonjour services (HomeKit, AirPlay, Chromecast, Printers, NAS, etc.)
- **Map your network** by identifying hostnames, IP addresses, and service ports
- **Generate Avahi configuration files** for Linux systems to advertise discovered services
- **Troubleshoot network issues** by seeing what services are actually broadcasting
- **Audit smart home devices** and IoT equipment on your network

### Common Use Cases

- Finding all HomeKit accessories on your network
- Discovering network printers and scanners
- Locating media servers (AirPlay, Chromecast, Sonos)
- Identifying file shares (SMB, AFP, NFS)
- Mapping SSH-enabled devices
- Creating service mirrors on Linux systems using Avahi

## Features

- ✅ Scans 30+ common service types (HomeKit, AirPlay, SMB, SSH, HTTP, Chromecast, etc.)
- ✅ Auto-discovers additional service types on your network
- ✅ Parallel scanning with configurable batch sizes for faster results
- ✅ Resolves hostnames to IP addresses
- ✅ Generates Avahi service configuration files for Linux
- ✅ Colorized, easy-to-read output
- ✅ Export results to text file
- ✅ Intelligent caching to avoid redundant DNS queries
- ✅ Verbose debug mode for troubleshooting

## Installation

### Prerequisites

**macOS only** - This script uses `dns-sd`, which is built into macOS.

No additional dependencies required! The script uses standard macOS command-line tools:
- `dns-sd` (built-in mDNS/Bonjour client)
- `bash` (v3.2+ included with macOS)
- Standard Unix utilities (`awk`, `sed`, `grep`)

### Download

```bash
# Download the script
curl -O https://raw.githubusercontent.com/lukszar/mDNS-discovery/master/mdns_scan.sh

# Make it executable
chmod +x mdns_scan.sh

# Optional: Move to a directory in your PATH
sudo mv mdns_scan.sh /usr/local/bin/mdns_scan
```

Or clone the repository:

```bash
git clone https://github.com/lukszar/mDNS-discovery.git
cd mDNS-discovery
chmod +x mdns_scan.sh
```

## Usage

### Basic Scan

Simply run the script to scan and display all discovered devices:

```bash
./mdns_scan.sh
```

This will:
1. Discover all available mDNS service types
2. Scan for devices advertising each service
3. Resolve hostnames and IP addresses
4. Display results in a formatted, colorized output

### Command-Line Options

```
Usage: ./mdns_scan.sh [OPTIONS]

OPTIONS:
    -a, --avahi-files       Generate Avahi config files in current directory
    -d DIRECTORY            Save Avahi config files to specified directory
    -o FILE                 Save scan output to FILE
    -t SECONDS              Scan timeout per service (default: 2)
    -b NUMBER               Batch size for parallel scanning (default: 10)
    -v                      Verbose mode (show debug info)
    -h                      Show help message
```

### Examples

**Basic scan with results saved to file:**
```bash
./mdns_scan.sh -o network_scan.txt
```

**Generate Avahi configuration files:**
```bash
./mdns_scan.sh -a
```

**Save Avahi files to specific directory:**
```bash
./mdns_scan.sh -d /tmp/avahi-configs
```

**Longer timeout for slower networks:**
```bash
./mdns_scan.sh -t 5
```

**Faster scanning with larger batch size:**
```bash
./mdns_scan.sh -b 20
```

**Verbose mode for debugging:**
```bash
./mdns_scan.sh -v
```

**Combined options:**
```bash
./mdns_scan.sh -a -o scan_results.txt -t 3 -v
```

## Output

### Console Output

The script provides colorized, structured output showing:

```
═══════════════════════════════════════════════════════════════
  mDNS/Bonjour Network Scanner
═══════════════════════════════════════════════════════════════

Scan Configuration:
  • Timeout per service: 2s
  • Batch size: 10 services in parallel
  • Verbose mode: false

═══════════════════════════════════════════════════════════════
  SCANNING NETWORK
═══════════════════════════════════════════════════════════════

Step 1: Discovering all service types on network...

Found 45 unique service types to scan

Step 2: Scanning service types in batches of 10...

▶ Scanning: HomeKit (1/45) [_hap._tcp]

  Device #1: Living Room HomePod
  ├─ Service Type: _hap._tcp
  ├─ Hostname: HomePod-Living-Room.local
  ├─ Port: 80
  └─ IP Address: 192.168.1.50

...
```

### Avahi Configuration Files

When using `-a` or `-d` options, the script generates:

1. **avahi-hosts** - Hostname to IP mappings
2. **[hostname].service** - XML service definition files for each device

These files can be used on Linux systems with Avahi to advertise discovered services.

## Supported Service Types

The script scans for 30+ common service types including:

| Service Type | Description |
|--------------|-------------|
| `_hap._tcp` | HomeKit Accessories |
| `_airplay._tcp` | AirPlay Devices |
| `_raop._tcp` | AirTunes/Remote Audio |
| `_smb._tcp` | Samba/SMB File Shares |
| `_ssh._tcp` | SSH Servers |
| `_http._tcp` / `_https._tcp` | Web Servers |
| `_printer._tcp` / `_ipp._tcp` | Network Printers |
| `_googlecast._tcp` | Chromecast Devices |
| `_spotify-connect._tcp` | Spotify Connect |
| `_sonos._tcp` | Sonos Speakers |
| `_homebridge._tcp` | Homebridge Instances |

Plus many more! The script also auto-discovers additional service types advertised on your network.

## Performance

- **Parallel scanning**: Processes multiple services simultaneously (configurable batch size)
- **Intelligent caching**: Avoids redundant DNS lookups for duplicate services
- **Early termination**: Stops waiting as soon as results are received
- **Typical scan time**: 2-5 minutes for a home network with 20-30 devices

## Troubleshooting

### No devices found

- Ensure devices are powered on and connected to the network
- Some devices may not advertise mDNS services
- Try increasing timeout: `./mdns_scan.sh -t 5`
- Check firewall settings (mDNS uses UDP port 5353)

### Slow scanning

- Reduce batch size: `./mdns_scan.sh -b 5`
- Increase timeout for better results: `./mdns_scan.sh -t 3`
- Use verbose mode to see what's happening: `./mdns_scan.sh -v`

### Permission errors

- Ensure script is executable: `chmod +x mdns_scan.sh`
- For Avahi file creation, ensure write permissions in target directory

## Technical Details

- **Platform**: macOS (requires `dns-sd` command)
- **Shell**: Bash 3.2+
- **Protocol**: mDNS (Multicast DNS) / DNS-SD (DNS Service Discovery)
- **Port**: UDP 5353 (multicast)
- **Timeout**: Configurable per-service timeout (default 2s)
- **Caching**: Temporary cache cleared on exit

## Contributing

Contributions are welcome! Feel free to:

- Report bugs
- Suggest new features
- Add support for additional service types
- Improve documentation
- Submit pull requests

## License

This project is free and open source software.

**MIT License**

Copyright (c) 2024

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Author

Created for network discovery and smart home management.

## Changelog

### v1.0.0
- Initial release
- Support for 30+ common service types
- Parallel scanning with configurable batch sizes
- Avahi configuration file generation
- Intelligent caching and early termination
- Colorized output

---

**Repository**: [https://github.com/lukszar/mDNS-discovery](https://github.com/lukszar/mDNS-discovery)

**Star this repo if you find it useful!** ⭐

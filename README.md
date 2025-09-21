# Video Playback Benchmark

A comprehensive video playback performance assessment tool for FreeBSD and GhostBSD systems with **intelligent performance rating and analysis**. This script evaluates hardware acceleration capabilities, measures system resource usage, and provides **actionable performance insights** with clear ratings and recommendations.

[![License: BSD](https://img.shields.io/badge/License-BSD-blue.svg)](https://opensource.org/licenses/BSD-3-Clause)
[![Shell Script](https://img.shields.io/badge/Shell-POSIX-green.svg)](https://en.wikipedia.org/wiki/POSIX)
[![FreeBSD](https://img.shields.io/badge/FreeBSD-Compatible-red.svg)](https://www.freebsd.org/)
[![Version](https://img.shields.io/badge/Version-2.2-brightgreen.svg)](https://github.com/xcrsz/video-playback-bench)

## 🌟 What's New in v2.2

### 🎯 **Intelligent Performance Rating System**
- **Overall System Rating**: Instant EXCELLENT/GOOD/FAIR/POOR/BAD assessment
- **Performance Distribution Analysis**: See exactly how your system performs across all tests
- **Codec-Specific Recommendations**: Targeted advice for each video format
- **Hardware Acceleration Benefits**: Quantified CPU savings and performance gains
- **Smart Recommendations**: Actionable advice based on your actual results

### 📊 **Enhanced Reporting**
- Clear performance summaries with emojis and visual indicators
- Side-by-side software vs hardware acceleration comparison
- Codec performance tables with specific recommendations
- System efficiency metrics and optimization guidance

## ✨ Core Features

### Performance Analysis
- **5-Level Support Rating**: Precise performance scoring (Excellent/Good/Fair/Poor/Bad)
- **Hardware Acceleration Testing**: Comprehensive VAAPI and VDPAU evaluation
- **Multi-Format Support**: Test any video format supported by FFmpeg/mpv
- **Resource Monitoring**: CPU usage, memory consumption, disk I/O tracking
- **Frame Drop Analysis**: Precise detection and performance impact assessment

### Advanced Capabilities
- **Stress Testing**: Find your system's maximum concurrent stream capacity
- **Memory Monitoring**: Track RAM usage patterns during playback
- **Temperature Monitoring**: Multi-core CPU temperature tracking
- **I/O Performance**: Monitor disk throughput and operations
- **Hardware Detection**: Automatic GPU and acceleration capability discovery

### Output Formats
- **Markdown Reports**: Human-readable with performance summaries and recommendations
- **CSV Data**: Raw metrics for spreadsheet analysis and automation
- **JSON Export**: Structured data for integration and custom processing

## 📋 Requirements

### System Requirements
- **OS**: FreeBSD 14.0+ or GhostBSD
- **Shell**: POSIX-compatible shell (`/bin/sh`)
- **Architecture**: x86_64 or ARM64
- **Disk Space**: ~100MB for temporary files during testing

### Required Packages
```bash
pkg install mpv ffmpeg
```

### Optional Packages (Auto-installable)
```bash
pkg install libva-utils vdpauinfo bc
```

### Hardware Support
- **CPU**: Any modern processor
- **GPU**: Optional but recommended for hardware acceleration
  - Intel integrated graphics (VAAPI)
  - NVIDIA graphics (VDPAU) 
  - AMD graphics (VAAPI)

## 🚀 Quick Start

### One-Line Install & Test
```bash
# Download, install dependencies, and test
curl -fsSL https://raw.githubusercontent.com/xcrsz/video-playback-bench/main/video-playback-bench.sh | \
AUTO_INSTALL=1 sh -s video.mp4
```

### Manual Installation
```bash
# Download the script
curl -O https://raw.githubusercontent.com/xcrsz/video-playback-bench/main/video-playback-bench.sh
chmod +x video-playback-bench.sh

# Install dependencies
pkg install mpv ffmpeg libva-utils vdpauinfo

# Run your first test
./video-playback-bench.sh video.mp4
```

## 📖 Usage Examples

### Basic Performance Assessment
```bash
# Get instant performance rating for a video file
./video-playback-bench.sh video.mp4

# Test multiple files with performance summary
./video-playback-bench.sh *.mkv *.mp4
```

### Comprehensive System Analysis
```bash
# Full system assessment with detailed report
./video-playback-bench.sh \
  -d 30 \
  -m auto,none,vaapi,vdpau \
  --memory-monitor \
  --detailed-gpu \
  -o performance-report.md \
  --csv raw-data.csv \
  videos/*.mp4
```

### Hardware Acceleration Evaluation
```bash
# Compare software vs hardware decoding performance
./video-playback-bench.sh -m none,vaapi,vdpau video.mp4

# Test only hardware acceleration
./video-playback-bench.sh -m auto video.mp4
```

### Stress Testing
```bash
# Find maximum concurrent streams your system can handle
./video-playback-bench.sh --stress 16 --stress-target-level 3 video.mp4

# Mixed workload stress testing
./video-playback-bench.sh --stress 8 --stress-mixed *.mkv
```

### Automation & CI/CD
```bash
# Quiet mode for automated testing
./video-playback-bench.sh -q --json results.json videos/

# Generate only CSV for data processing
./video-playback-bench.sh --csv performance-data.csv *.mp4
```

## 🎯 Understanding Performance Ratings

### Support Level Scale
The benchmark uses a scientific 5-point scale based on industry standards:

| Level | Criteria | Description | Use Case |
|-------|----------|-------------|----------|
| **🌟 5 - Excellent** | ≤0.1% drops, ≤40% CPU | Perfect playback, minimal resources | 4K streaming, professional use |
| **✅ 4 - Good** | ≤1.0% drops, ≤60% CPU | Smooth playback, moderate usage | HD streaming, daily use |
| **⚠️ 3 - Fair** | ≤5.0% drops, ≤85% CPU | Acceptable quality, higher usage | Standard definition, older hardware |
| **❌ 2 - Poor** | ≤20% drops | Noticeable stuttering | Reduced quality settings needed |
| **💥 1 - Bad** | >20% drops | Severe stuttering | Hardware upgrade required |

### Performance Summary Interpretation

#### Overall System Rating
```
### Overall System Rating: ✅ GOOD

**Performance Distribution:**
- 🌟 Excellent (Level 5): 3 tests (60.0%)
- ✅ Good (Level 4): 2 tests (40.0%)
- ⚠️ Fair (Level 3): 0 tests (0.0%)

**System Efficiency:**
- Average CPU Usage: 34.2%
- Hardware Acceleration Success Rate: 100.0% (5/5 tests)
```

**What this means:**
- **GOOD rating**: Your system handles most video content very well
- **60% Excellent**: Most tests achieved perfect playback quality
- **34.2% CPU**: Efficient resource usage with room for multitasking
- **100% HW success**: Hardware acceleration is working optimally

#### Hardware Acceleration Analysis
```
**Software vs Hardware Decoding Comparison:**
- Software decoding: 78.3% CPU, Level 3.2
- Hardware decoding: 34.2% CPU, Level 4.8
- CPU savings from hardware acceleration: 56.3%
- Performance improvement: 1.6 levels
```

**What this means:**
- Hardware acceleration reduces CPU usage by over 50%
- Significant performance improvement (1.6 levels higher)
- Your GPU is effectively handling video decode tasks

## ⚙️ Command Line Reference

### Basic Options
| Option | Description | Default | Example |
|--------|-------------|---------|---------|
| `-d SECONDS` | Test duration per mode | `30` | `-d 60` |
| `-m MODES` | Hardware modes to test | `none,auto` | `-m vaapi,vdpau,none` |
| `-q` | Quiet mode (minimal output) | Off | `-q` |
| `-v` | Verbose mode (detailed logging) | Off | `-v` |
| `-h, --help` | Show help and examples | - | `--help` |

### Output Options
| Option | Description | Example |
|--------|-------------|---------|
| `-o FILE` | Save markdown report | `-o report.md` |
| `--csv FILE` | Export raw CSV data | `--csv data.csv` |
| `--json FILE` | Export JSON data | `--json results.json` |

### Advanced Testing
| Option | Description | Default | Example |
|--------|-------------|---------|---------|
| `--stress N` | Test up to N concurrent streams | `0` | `--stress 8` |
| `--stress-target-level L` | Target performance level (1-5) | `4` | `--stress-target-level 3` |
| `--stress-mixed` | Mixed workload testing | Off | `--stress-mixed` |
| `--memory-monitor` | Track memory usage | Off | `--memory-monitor` |
| `--detailed-gpu` | Comprehensive GPU info | Off | `--detailed-gpu` |

## 📊 Output Formats Explained

### Markdown Report
Human-readable report with:
- **Performance Rating Summary**: Overall system assessment with ratings
- **Codec Analysis Table**: Performance by video format with recommendations  
- **Hardware Acceleration Benefits**: Quantified improvements and savings
- **Optimization Recommendations**: Specific advice for your system
- **Detailed Results Table**: Complete test data with verdicts

### CSV Export
Raw performance data including:
```csv
file,codec,resolution,fps,bitrate,mode,avg_cpu_pct,max_cpu_pct,decoder_drops,vo_drops,drop_rate_pct,support_level,io_tps_avg,io_MBps_avg,notes
```
Perfect for:
- Spreadsheet analysis and charting
- Database import and processing
- Custom data analysis workflows
- Performance tracking over time

### JSON Export
Structured data with:
```json
{
  "metadata": { "system_info": "...", "test_config": "..." },
  "results": [ { "file": "...", "performance": "..." } ],
  "summary": { "overall_rating": "...", "recommendations": "..." }
}
```

## 🔧 Environment Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `AUTO_INSTALL=1` | Auto-install missing packages | `AUTO_INSTALL=1 ./script.sh` |
| `TMPDIR` | Custom temporary directory | `TMPDIR=/var/tmp ./script.sh` |
| `MPV_OPTS` | Additional mpv player options | `MPV_OPTS="--scale=bilinear" ./script.sh` |

## 🎯 Real-World Use Cases

### System Administration
```bash
# Evaluate new server for video streaming
./video-playback-bench.sh --stress 16 -o server-assessment.md content/*.mp4

# Compare GPU driver performance after updates
./video-playback-bench.sh -m vaapi,vdpau --json before-update.json videos/
# ... update drivers ...
./video-playback-bench.sh -m vaapi,vdpau --json after-update.json videos/
```

### Development & Testing
```bash
# CI/CD performance regression testing
./video-playback-bench.sh -q --csv ci-results.csv test-vectors/
[ "$(awk -F',' 'NR>1 {if($13<4) count++} END {print count+0}' ci-results.csv)" -eq 0 ] || exit 1

# Validate hardware acceleration after driver changes
./video-playback-bench.sh -m auto --json validation.json reference-videos/
```

### Home Media Server Setup
```bash
# Determine optimal settings for Plex/Jellyfin server
./video-playback-bench.sh --stress 8 --memory-monitor -o media-server-report.md \
  sample-content/*.{mp4,mkv,avi}

# Test 4K content capabilities
./video-playback-bench.sh -d 60 -m auto 4k-samples/*.mp4
```

## 🛠️ Troubleshooting

### Common Issues

#### Missing Dependencies
```bash
# Error: mpv command not found
pkg install mpv

# Error: ffprobe command not found  
pkg install ffmpeg

# Error: vainfo command not found (optional)
pkg install libva-utils
```

#### Hardware Acceleration Not Working
```bash
# Check VAAPI support
vainfo

# Check VDPAU support  
vdpauinfo

# Update graphics drivers
pkg update && pkg upgrade drm-kmod mesa-libs

# Load kernel modules
kldload i915kms    # Intel
kldload amdgpu     # AMD
```

#### Permission Issues
```bash
# Script not executable
chmod +x video-playback-bench.sh

# GPU access issues
pw groupmod video -m $(whoami)
# Then logout and login again
```

#### Poor Performance Results
```bash
# Reduce test duration for quick checks
./video-playbook-bench.sh -d 15 video.mp4

# Use lighter mpv settings
MPV_OPTS="--scale=bilinear --dither=no" ./video-playbook-bench.sh video.mp4

# Check system load
top
# Close unnecessary applications before testing
```

### Debug Mode
```bash
# Enable verbose logging for troubleshooting
./video-playbook-bench.sh -v video.mp4

# Check system logs for GPU/driver issues
tail -f /var/log/messages

# Verify mpv hardware acceleration manually
mpv --hwdec=vaapi --vo=gpu video.mp4
```

## 🚀 Performance Optimization

### System Tuning
```bash
# Optimize I/O scheduler for media workloads
echo "deadline" > /sys/block/ada0/queue/scheduler

# Increase system limits for high-performance scenarios
sysctl kern.maxfiles=32768
sysctl net.inet.tcp.sendspace=262144

# CPU frequency scaling for consistent performance
sysctl dev.cpu.0.freq_levels  # Check available frequencies
sysctl dev.cpu.0.freq=2400    # Set fixed frequency if needed
```

### Hardware Acceleration Setup
```bash
# Ensure proper GPU drivers are loaded
kldload i915kms   # Intel integrated graphics
kldload amdgpu    # AMD graphics
# Note: NVIDIA requires proprietary drivers

# Add user to video group for GPU access
pw groupmod video -m username

# Verify GPU acceleration is available
vainfo  # For Intel/AMD
vdpauinfo  # For NVIDIA
```

### mpv Configuration
Create `~/.config/mpv/mpv.conf` for optimal settings:
```ini
# Hardware acceleration
hwdec=auto-safe
vo=gpu

# Performance optimizations
video-sync=display-resample
interpolation=yes
tscale=oversample

# Quality vs performance balance
scale=ewa_lanczossharp
cscale=ewa_lanczossoft
dscale=mitchell

# GPU-specific optimizations
gpu-api=opengl
opengl-pbo=yes
```

### Stress Testing Interpretation
```bash
# Test increasing concurrent streams until performance degrades
./video-playbook-bench.sh --stress 1 video.mp4   # Baseline
./video-playbook-bench.sh --stress 4 video.mp4   # Typical load
./video-playbook-bench.sh --stress 8 video.mp4   # High load
./video-playbook-bench.sh --stress 16 video.mp4  # Maximum capacity
```

## 📈 Integration Examples

### Automated Testing Pipeline
```bash
#!/bin/sh
# performance-test.sh - Automated performance validation

RESULTS_DIR="/var/log/performance-tests"
DATE=$(date +%Y%m%d_%H%M%S)

# Run comprehensive test
./video-playbook-bench.sh \
  --json "${RESULTS_DIR}/test_${DATE}.json" \
  --csv "${RESULTS_DIR}/test_${DATE}.csv" \
  -q \
  test-content/*.mp4

# Check if performance meets minimum requirements
awk -F',' '
NR>1 { 
  if ($13 < 3) poor_performance++
  total_tests++
} 
END { 
  failure_rate = (poor_performance/total_tests)*100
  if (failure_rate > 20) exit 1
}' "${RESULTS_DIR}/test_${DATE}.csv"
```

### Monitoring Integration
```bash
# Cron job for periodic performance monitoring
# /etc/crontab entry:
0 2 * * 0 /usr/local/bin/video-playbook-bench.sh -q --json /var/log/weekly-perf.json /usr/local/share/test-videos/*.mp4
```

## 🤝 Contributing

### Bug Reports
Please include:
- FreeBSD version and architecture (`uname -a`)
- Complete error messages and logs (`-v` output)
- Hardware configuration (CPU, GPU, RAM)
- Sample video files (if possible to share)

### Feature Requests
- Describe the specific use case
- Explain expected behavior and benefits
- Consider performance impact and backward compatibility

### Development Setup
```bash
# Clone the repository
git clone https://github.com/xcrsz/video-playbook-bench.git
cd video-playbook-bench

# Run the test suite
./test-suite.sh

# Check script syntax
sh -n video-playbook-bench.sh

# Lint with shellcheck (if available)
shellcheck video-playbook-bench.sh
```

## 📄 License

This project is licensed under the BSD 3-Clause License. See the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- **FreeBSD Project** - Excellent multimedia framework and OS foundation
- **mpv Development Team** - Powerful, efficient media player
- **FFmpeg Project** - Comprehensive media analysis and processing
- **Mesa Project** - Open-source graphics drivers
- **Community Contributors** - Bug reports, testing, and feature suggestions

## 📚 Related Resources

### Essential Tools
- [mpv Player](https://mpv.io/) - A free, open source, and cross-platform media player
- [FFmpeg](https://ffmpeg.org/) - Complete solution for media processing
- [Mesa](https://www.mesa3d.org/) - Open-source graphics drivers

### FreeBSD Resources
- [FreeBSD Multimedia](https://www.freebsd.org/multimedia/) - Official multimedia resources
- [FreeBSD Graphics](https://wiki.freebsd.org/Graphics) - Graphics setup and troubleshooting
- [FreeBSD Handbook](https://docs.freebsd.org/en/books/handbook/) - Comprehensive system guide

### Hardware Acceleration
- [VAAPI Documentation](https://01.org/linuxgraphics/community/vaapi) - Video Acceleration API
- [VDPAU Documentation](https://www.freedesktop.org/wiki/Software/VDPAU/) - Video Decode and Presentation API

## 📞 Support

- **Documentation**: [GitHub Wiki](https://github.com/xcrsz/video-playbook-bench/wiki)
- **Issues**: [GitHub Issues](https://github.com/xcrsz/video-playbook-bench/issues)
- **Discussions**: [FreeBSD Forums](https://forums.freebsd.org/)
- **IRC**: `#freebsd-multimedia` on Libera.Chat
- **Matrix**: `#freebsd-multimedia:matrix.org`

---

**Version**: 2.2  
**Last Updated**: September 2025  
**Compatibility**: FreeBSD 14.0+, GhostBSD  
**Maintainer**: [@xcrsz](https://github.com/xcrsz)

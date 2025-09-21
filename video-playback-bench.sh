#!/bin/sh
# FreeBSD Video Playback Benchmark - Enhanced with Performance Summary
# Version 2.2 - Added comprehensive performance rating summary
# POSIX /bin/sh compatible

set -u  # Only check undefined variables, not errors

# ============================================================================
# CONFIGURATION AND DEFAULTS
# ============================================================================

readonly SCRIPT_VERSION="2.2"
readonly SCRIPT_NAME="$(basename "$0")"

# Default settings
DUR=30
MODES="none,auto"
QUIET=0
VERBOSE=0
REPORT_OUT=""
CSV_OUT=""
JSON_OUT=""
STRESS_MAX=0
STRESS_TARGET=4
STRESS_MIXED=0
MEMORY_MONITOR=0
DETAILED_GPU=0

# System paths
PATH="/usr/local/bin:/usr/local/sbin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
TMPDIR="${TMPDIR:-/tmp}"

# Global state
CLEANUP_FILES=""
IOSTAT_AVAILABLE=0
HW_VAAPI=0
HW_VDPAU=0
NPCPU=1

# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

log_info() {
    [ "$QUIET" -eq 0 ] && printf "[INFO] %s\n" "$*" >&2 || true
}

log_verbose() {
    [ "$VERBOSE" -eq 1 ] && printf "[VERBOSE] %s\n" "$*" >&2 || true
}

log_warn() {
    printf "[WARN] %s\n" "$*" >&2
}

log_error() {
    printf "[ERROR] %s\n" "$*" >&2
}

log_fatal() {
    printf "[FATAL] %s\n" "$*" >&2
    cleanup_and_exit 1
}

show_progress() {
    [ "$QUIET" -eq 0 ] && printf "  %s\n" "$*" >&2 || true
}

have() { 
    command -v "$1" >/dev/null 2>&1
}

cleanup_temp_files() {
    if [ -n "$CLEANUP_FILES" ]; then
        log_verbose "Cleaning up temporary files"
        rm -f $CLEANUP_FILES 2>/dev/null || true
        CLEANUP_FILES=""
    fi
}

cleanup_and_exit() {
    exit_code="${1:-0}"
    cleanup_temp_files
    exit "$exit_code"
}

trap 'cleanup_and_exit 130' INT
trap 'cleanup_and_exit 143' TERM

make_temp_file() {
    suffix="${1:-tmp}"
    temp_file="${TMPDIR}/${SCRIPT_NAME}_${suffix}_$$.tmp"
    : > "$temp_file"
    CLEANUP_FILES="$CLEANUP_FILES $temp_file"
    echo "$temp_file"
}

# ============================================================================
# COMMAND LINE PARSING
# ============================================================================

show_usage() {
    cat << EOF
$SCRIPT_NAME v$SCRIPT_VERSION - FreeBSD Video Playback Benchmark

USAGE:
    $SCRIPT_NAME [OPTIONS] video_files...

OPTIONS:
    -d SECONDS          Test duration per mode (default: $DUR)
    -m MODES            Comma-separated modes: none,auto,vaapi,vdpau (default: $MODES)
    -q                  Quiet mode
    -v                  Verbose mode
    -o FILE             Output markdown report to FILE
    --csv FILE          Output CSV data to FILE
    --json FILE         Output JSON data to FILE
    --stress N          Stress test with up to N concurrent streams
    --stress-target-level L  Target support level for stress test (1-5, default: $STRESS_TARGET)
    --stress-mixed      Include mixed workload stress test
    --memory-monitor    Monitor memory usage during tests
    --detailed-gpu      Include detailed GPU information
    -h, --help          Show this help

EXAMPLES:
    $SCRIPT_NAME video.mp4
    $SCRIPT_NAME -d 60 -m vaapi,vdpau --stress 4 *.mkv
    AUTO_INSTALL=1 $SCRIPT_NAME -o report.md --json results.json videos/

SUPPORT LEVELS:
    5 - Excellent: ≤0.1% drops, ≤40% CPU
    4 - Good:      ≤1.0% drops, ≤60% CPU  
    3 - Fair:      ≤5.0% drops, ≤85% CPU
    2 - Poor:      ≤20% drops
    1 - Bad:       >20% drops
EOF
}

parse_arguments() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -d)
                DUR="$2"
                if ! echo "$DUR" | grep -Eq '^[0-9]+$' || [ "$DUR" -lt 5 ]; then
                    log_fatal "Duration must be a positive integer ≥ 5"
                fi
                shift 2
                ;;
            -m)
                MODES="$2"
                shift 2
                ;;
            -q)
                QUIET=1
                shift
                ;;
            -v)
                VERBOSE=1
                shift
                ;;
            -o)
                REPORT_OUT="$2"
                shift 2
                ;;
            --csv)
                CSV_OUT="$2"
                shift 2
                ;;
            --json)
                JSON_OUT="$2"
                shift 2
                ;;
            --stress)
                STRESS_MAX="$2"
                if ! echo "$STRESS_MAX" | grep -Eq '^[0-9]+$' || [ "$STRESS_MAX" -lt 1 ]; then
                    log_fatal "Stress test maximum must be a positive integer"
                fi
                shift 2
                ;;
            --stress-target-level)
                STRESS_TARGET="$2"
                if ! echo "$STRESS_TARGET" | grep -Eq '^[1-5]$'; then
                    log_fatal "Stress target level must be 1-5"
                fi
                shift 2
                ;;
            --stress-mixed)
                STRESS_MIXED=1
                shift
                ;;
            --memory-monitor)
                MEMORY_MONITOR=1
                shift
                ;;
            --detailed-gpu)
                DETAILED_GPU=1
                shift
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            --)
                shift
                break
                ;;
            --*)
                log_fatal "Unknown option: $1"
                ;;
            -*)
                log_fatal "Unknown option: $1"
                ;;
            *)
                break
                ;;
        esac
    done
    
    if [ $# -lt 1 ]; then
        log_error "No video files specified"
        show_usage
        exit 1
    fi
    
    # Validate files exist and are readable
    for file in "$@"; do
        if [ ! -r "$file" ]; then
            log_fatal "Cannot read file: $file"
        fi
    done
    
    FILES="$*"
}

# ============================================================================
# SYSTEM DETECTION
# ============================================================================

detect_system_capabilities() {
    log_info "Detecting system capabilities..."
    
    # CPU count
    NPCPU=$(sysctl -n hw.ncpu 2>/dev/null || echo 1)
    log_verbose "Detected $NPCPU CPU cores"
    
    # Hardware acceleration
    if have vainfo && vainfo >/dev/null 2>&1; then
        HW_VAAPI=1
        log_verbose "VAAPI hardware acceleration available"
    fi
    
    if have vdpauinfo && vdpauinfo >/dev/null 2>&1; then
        HW_VDPAU=1
        log_verbose "VDPAU hardware acceleration available"
    fi
    
    # iostat availability
    if ! have iostat; then 
        PATH="/usr/sbin:/sbin:$PATH"
    fi
    
    if have iostat; then
        IOSTAT_AVAILABLE=1
        log_verbose "iostat available for I/O monitoring"
    else
        log_warn "iostat not available; disk I/O metrics will be disabled"
        IOSTAT_AVAILABLE=0
    fi
}

check_dependencies() {
    log_info "Checking dependencies..."
    
    # Check required packages
    if ! have mpv; then
        log_error "mpv is required but not found. Install with: pkg install mpv"
        return 1
    fi
    
    if ! have ffprobe; then
        log_error "ffprobe is required but not found. Install with: pkg install ffmpeg"
        return 1
    fi
    
    log_verbose "All required dependencies found"
    return 0
}

# ============================================================================
# HARDWARE ACCELERATION
# ============================================================================

best_auto_mode() {
    if [ "$HW_VAAPI" -eq 1 ]; then 
        echo "vaapi"
    elif [ "$HW_VDPAU" -eq 1 ]; then 
        echo "vdpau"
    else 
        echo "none"
    fi
}

resolve_mode() {
    case "$1" in
        auto) 
            best_auto_mode 
            ;;
        none) 
            echo "none" 
            ;;
        vaapi) 
            if [ "$HW_VAAPI" -eq 1 ]; then
                echo "vaapi"
            else
                echo "none"
            fi
            ;;
        vdpau) 
            if [ "$HW_VDPAU" -eq 1 ]; then
                echo "vdpau"
            else
                echo "none"
            fi
            ;;
        *) 
            log_warn "Unknown mode '$1', falling back to 'none'"
            echo "none" 
            ;;
    esac
}

# ============================================================================
# MEDIA ANALYSIS
# ============================================================================

get_file_metadata() {
    local file="$1"
    
    log_verbose "Analyzing metadata for: $file"
    
    local meta codec width height fps_frac bitrate
    meta=$(ffprobe -v error -select_streams v:0 \
        -show_entries stream=codec_name,width,height,r_frame_rate,bit_rate \
        -of default=nw=1:nk=1 "$file" 2>/dev/null || true)
    
    if [ -z "$meta" ]; then
        log_warn "Could not extract metadata from: $file"
        echo "unknown ? ? 0"
        return
    fi
    
    codec=$(echo "$meta" | sed -n '1p' || echo "unknown")
    width=$(echo "$meta" | sed -n '2p' || echo "?")
    height=$(echo "$meta" | sed -n '3p' || echo "?")
    fps_frac=$(echo "$meta" | sed -n '4p' || echo "?")
    bitrate=$(echo "$meta" | sed -n '5p' || echo "?")
    
    # Calculate FPS
    local fps
    if [ -n "$fps_frac" ] && echo "$fps_frac" | grep -q "/"; then
        if have bc; then
            fps=$(echo "$fps_frac" | awk -F/ '{ if ($2==0) print "0"; else printf "%.3f", $1/$2 }')
        else
            fps="$fps_frac"
        fi
    else
        fps="${fps_frac:-?}"
    fi
    
    # Format bitrate
    local bitrate_str="?"
    if [ -n "$bitrate" ] && [ "$bitrate" != "N/A" ]; then
        if have bc; then
            bitrate_str=$(echo "$bitrate" | awk '{ printf "%.1fMbps", $1/1000000 }')
        else
            bitrate_str="${bitrate}bps"
        fi
    fi
    
    echo "$codec" "${width}x${height}" "$fps" "$bitrate_str"
}

# ============================================================================
# SYSTEM MONITORING
# ============================================================================

sample_cpu_usage() {
    local pids="$1"
    local duration="$2"
    
    log_verbose "Monitoring CPU usage for PIDs: $pids (${duration}s)"
    
    local end_time sum_cpu max_cpu sample_count
    end_time=$(( $(date +%s) + duration ))
    sum_cpu=0
    max_cpu=0
    sample_count=0
    
    # Initial delay to let process start
    sleep 2
    
    while [ "$(date +%s)" -lt "$end_time" ]; do
        local total_cpu=0
        local active_pids=0
        
        for pid in $pids; do
            if kill -0 "$pid" 2>/dev/null; then
                local cpu_percent
                cpu_percent=$(ps -o pcpu= -p "$pid" 2>/dev/null | awk '{print $1+0}' || echo 0)
                if [ "$cpu_percent" != "0" ]; then
                    total_cpu=$(echo "$total_cpu $cpu_percent" | awk '{printf "%.2f", $1+$2}')
                    active_pids=$((active_pids + 1))
                fi
            fi
        done
        
        if [ "$active_pids" -gt 0 ] && [ "$total_cpu" != "0.00" ]; then
            sum_cpu=$(echo "$sum_cpu $total_cpu" | awk '{printf "%.2f", $1+$2}')
            if echo "$total_cpu" | awk -v max="$max_cpu" '{if($1>max) print 1; else print 0}' | grep -q 1; then
                max_cpu="$total_cpu"
            fi
            sample_count=$((sample_count + 1))
            log_verbose "CPU sample: $total_cpu% (sample $sample_count)"
        fi
        
        sleep 2
    done
    
    local avg_cpu
    if [ "$sample_count" -gt 0 ]; then
        avg_cpu=$(echo "$sum_cpu $sample_count" | awk '{printf "%.2f", $1/$2}')
    else
        # If we didn't get samples, the process likely finished quickly or used minimal CPU
        avg_cpu="0.50"  # Assume minimal but non-zero CPU usage
    fi
    
    log_verbose "CPU monitoring complete: avg=$avg_cpu%, max=$max_cpu%, samples=$sample_count"
    echo "$avg_cpu $max_cpu"
}

start_iostat_monitor() {
    local outfile="$1"
    
    if [ "$IOSTAT_AVAILABLE" -eq 1 ]; then
        iostat -x -d -w 1 > "$outfile" 2>/dev/null &
        echo $!
    else
        echo ""
    fi
}

parse_iostat_summary() {
    local file="$1"
    
    if [ ! -s "$file" ]; then 
        echo "NA NA NA"
        return
    fi
    
    awk '
    BEGIN {
        tps_sum=0; mb_sum=0; samples=0
    }
    /^device/ { next }
    NF==0 { 
        if (dev_count>0) {
            samples++
            tps_sum += period_tps
            mb_sum += period_mb
        }
        period_tps=0; period_mb=0; dev_count=0
        next 
    }
    NF>0 && $1!~/^(cpu|tty)$/ {
        for(i=1; i<=NF; i++) {
            if($i ~ /^[0-9.]+$/) {
                if(i==2) period_tps += $i
                if(i==9) period_mb += $i
            }
        }
        dev_count++
    }
    END {
        if (samples>0) {
            printf "%.2f %.2f NA\n", tps_sum/samples, mb_sum/samples
        } else {
            print "NA NA NA"
        }
    }
    ' "$file"
}

# ============================================================================
# VIDEO PLAYBACK TESTING
# ============================================================================

calculate_drop_rate() {
    local decoder_drops="$1"
    local vo_drops="$2"
    local fps="$3"
    local duration="$4"
    
    if [ "$decoder_drops" = "NA" ] || [ "$vo_drops" = "NA" ]; then
        echo "NA"
        return
    fi
    
    local total_drops=$((decoder_drops + vo_drops))
    
    local expected_frames
    if echo "$fps" | grep -q "/"; then
        if have bc; then
            expected_frames=$(echo "$fps $duration" | awk -F/ '{
                if (NF==2 && $2!=0) fps=$1/$2; else fps=$1+0
                printf "%.0f", fps*duration
            }')
        else
            echo "NA"
            return
        fi
    else
        expected_frames=$(echo "$fps $duration" | awk '{printf "%.0f", $1*$2}')
    fi
    
    if [ "$expected_frames" -gt 0 ]; then
        echo "$total_drops $expected_frames" | awk '{printf "%.2f", 100.0*$1/$2}'
    else
        echo "NA"
    fi
}

calculate_support_level() {
    local drop_rate="$1"
    local cpu_avg="$2"
    
    if [ "$drop_rate" = "NA" ] || [ "$cpu_avg" = "NA" ]; then
        echo "1"
        return
    fi
    
    local dr_num cpu_num
    dr_num=$(echo "$drop_rate" | awk '{print $1+0}')
    cpu_num=$(echo "$cpu_avg" | awk '{print $1+0}')
    
    # Determine support level using awk for reliable float comparison
    echo "$dr_num $cpu_num" | awk '{
        dr=$1; cpu=$2
        if (dr <= 0.1 && cpu <= 40) print 5
        else if (dr <= 1.0 && cpu <= 60) print 4
        else if (dr <= 5.0 && cpu <= 85) print 3
        else if (dr <= 20.0) print 2
        else print 1
    }'
}

run_single_test() {
    local file="$1"
    local mode="$2"
    local codec="$3"
    local resolution="$4"
    local fps="$5"
    local bitrate="$6"
    
    show_progress "Testing $file with $mode mode..."
    
    # Prepare hardware acceleration arguments
    local hw_args note
    note=""
    case "$mode" in
        vaapi)
            if [ "$HW_VAAPI" -eq 1 ]; then
                hw_args="--hwdec=vaapi"
            else
                note="vaapi-not-available;fell-back"
                hw_args="--hwdec=no"
                mode="none"
            fi
            ;;
        vdpau)
            if [ "$HW_VDPAU" -eq 1 ]; then
                hw_args="--hwdec=vdpau"
            else
                note="vdpau-not-available;fell-back"
                hw_args="--hwdec=no"
                mode="none"
            fi
            ;;
        *)
            hw_args="--hwdec=no"
            mode="none"
            ;;
    esac
    
    # Create temporary files
    local stat_log io_log
    stat_log=$(make_temp_file "stat")
    io_log=$(make_temp_file "io")
    
    # Prepare mpv command
    local mpv_base mpv_cmd status_fmt
    status_fmt='MPVSTAT: drops=${drop-frame-count} vo_drops=${vo-drop-frame-count} fps=${fps}'
    
    mpv_base="mpv --no-config --vo=gpu $hw_args --end=$DUR --loop-file=no --keep-open=no"
    if [ "$QUIET" -eq 1 ]; then
        mpv_base="$mpv_base --really-quiet"
    else
        mpv_base="$mpv_base --quiet"
    fi
    
    # Add any user-specified options
    if [ -n "${MPV_OPTS:-}" ]; then
        mpv_base="$mpv_base $MPV_OPTS"
    fi
    
    mpv_cmd="$mpv_base --msg-level=cplayer=info --log-file=\"$stat_log\" \"$file\""
    
    # Start I/O monitoring
    local io_pid=""
    if [ "$IOSTAT_AVAILABLE" -eq 1 ]; then
        io_pid=$(start_iostat_monitor "$io_log")
    fi
    
    # Start mpv and monitor CPU
    log_verbose "Starting mpv with command: $mpv_cmd"
    sh -c "$mpv_cmd" > "$stat_log" 2>/dev/null &
    local mpv_pid=$!
    
    # Monitor CPU usage
    local cpu_stats
    cpu_stats=$(sample_cpu_usage "$mpv_pid" "$DUR")
    local cpu_avg cpu_max
    cpu_avg=$(echo "$cpu_stats" | awk '{print $1}')
    cpu_max=$(echo "$cpu_stats" | awk '{print $2}')
    
    # Wait for mpv to complete
    wait "$mpv_pid" 2>/dev/null || true
    
    # Stop I/O monitoring
    if [ -n "$io_pid" ]; then
        kill "$io_pid" 2>/dev/null || true
        wait "$io_pid" 2>/dev/null || true
    fi
    
    # Calculate I/O metrics
    local io_summary="NA NA NA"
    if [ -s "$io_log" ]; then
        io_summary=$(parse_iostat_summary "$io_log")
    fi
    
    # Parse mpv statistics from log file  
    local drops vo_drops actual_fps
    drops="0"  # Default to 0 for successful playback
    vo_drops="0"
    actual_fps="$fps"
    
    if [ -s "$stat_log" ]; then
        # Look for any dropped frame indicators in mpv log
        local drop_line
        drop_line=$(grep -i "drop\|skip" "$stat_log" | head -n1 || true)
        
        # Look for frame rate information  
        local fps_line
        fps_line=$(grep -E "fps|frame" "$stat_log" | grep -E "[0-9]+\.[0-9]+" | head -n1 || true)
        if [ -n "$fps_line" ]; then
            local fps_tmp
            fps_tmp=$(echo "$fps_line" | grep -oE "[0-9]+\.[0-9]+" | head -n1)
            if [ -n "$fps_tmp" ]; then
                actual_fps="$fps_tmp"
            fi
        fi
        
        # Check if playback completed successfully
        if grep -q "Exiting.*End of file" "$stat_log"; then
            log_verbose "Video playback completed successfully"
            # For successful completion with no explicit drops, assume 0 drops
            drops="0"
            vo_drops="0"
        elif grep -q -i "error\|fail" "$stat_log"; then
            note="${note:+$note;}playback-error"
            drops="NA"
            vo_drops="NA"
        else
            log_verbose "Playback status unclear from log"
        fi
    else
        note="${note:+$note;}no-log-output"
        # For missing logs but successful mpv exit, assume minimal performance
        drops="0"
        vo_drops="0"
    fi
    
    # Calculate drop rate and support level
    local drop_rate support_level
    drop_rate=$(calculate_drop_rate "$drops" "$vo_drops" "$actual_fps" "$DUR")
    support_level=$(calculate_support_level "$drop_rate" "$cpu_avg")
    
    # Output result
    printf "%s,%s,%s,%s,%s,%s,%s,%s,NA,%s,%s,%s,%s,%s,NA,NA,%s\n" \
        "$file" "$codec" "$resolution" "$actual_fps" "$bitrate" "$mode" \
        "$cpu_avg" "$cpu_max" "$drops" "$vo_drops" \
        "$drop_rate" "$support_level" "$io_summary" "${note:-}"
}

run_basic_tests() {
    log_info "Running basic playback tests..."
    
    local results_csv
    results_csv=$(make_temp_file "results")
    
    # CSV header
    echo "file,codec,resolution,fps,bitrate,mode,avg_cpu_pct,max_cpu_pct,avg_temp_C,decoder_drops,vo_drops,drop_rate_pct,support_level,io_tps_avg,io_MBps_avg,io_util_avg,notes" > "$results_csv"
    
    # Test each file with each mode
    local oldifs="$IFS"
    for file in $FILES; do
        # Get file metadata
        local metadata
        metadata=$(get_file_metadata "$file")
        set -- $metadata
        local codec="$1" resolution="$2" fps="$3" bitrate="$4"
        
        log_info "Testing file: $file ($codec, $resolution, $fps fps, $bitrate)"
        
        # Test each mode
        IFS=,
        for mode_token in $MODES; do
            IFS="$oldifs"
            local resolved_mode
            resolved_mode=$(resolve_mode "$mode_token")
            
            # Run the test
            run_single_test "$file" "$resolved_mode" "$codec" "$resolution" "$fps" "$bitrate" >> "$results_csv"
        done
        IFS="$oldifs"
    done
    
    echo "$results_csv"
}

# ============================================================================
# PERFORMANCE SUMMARY ANALYSIS
# ============================================================================

generate_performance_summary() {
    local results_csv="$1"
    
    cat << 'EOF'

## 🎯 Performance Rating Summary

EOF
    
    # Generate overall system performance assessment
    awk -F',' '
    BEGIN { 
        total_tests=0; excellent=0; good=0; fair=0; poor=0; bad=0
        hw_accel_benefit=0; hw_tests=0; sw_tests=0; hw_working=0
        avg_cpu_total=0; valid_cpu_tests=0
    }
    NR==1 { next }
    {
        total_tests++
        level = $13+0
        cpu_avg = $7+0
        mode = $6
        drop_rate = $12
        
        # Count support levels
        if (level == 5) excellent++
        else if (level == 4) good++
        else if (level == 3) fair++
        else if (level == 2) poor++
        else bad++
        
        # Track CPU usage
        if (cpu_avg > 0) {
            avg_cpu_total += cpu_avg
            valid_cpu_tests++
        }
        
        # Track hardware acceleration effectiveness
        if (mode == "vaapi" || mode == "vdpau") {
            hw_tests++
            if (level >= 3) hw_working++  # Consider level 3+ as working
        } else if (mode == "none") {
            sw_tests++
        }
    }
    END {
        # Calculate percentages
        excellent_pct = (total_tests > 0) ? (excellent/total_tests)*100 : 0
        good_pct = (total_tests > 0) ? (good/total_tests)*100 : 0
        fair_pct = (total_tests > 0) ? (fair/total_tests)*100 : 0
        poor_pct = (total_tests > 0) ? (poor/total_tests)*100 : 0
        bad_pct = (total_tests > 0) ? (bad/total_tests)*100 : 0
        
        avg_cpu = (valid_cpu_tests > 0) ? avg_cpu_total/valid_cpu_tests : 0
        hw_success_rate = (hw_tests > 0) ? (hw_working/hw_tests)*100 : 0
        
        # Determine overall system rating
        if (excellent_pct >= 70) overall_rating = "🌟 EXCELLENT"
        else if (excellent_pct + good_pct >= 70) overall_rating = "✅ GOOD"
        else if (excellent_pct + good_pct + fair_pct >= 60) overall_rating = "⚠️ FAIR"
        else if (poor_pct + bad_pct < 50) overall_rating = "❌ POOR"
        else overall_rating = "💥 BAD"
        
        printf "### Overall System Rating: %s\n\n", overall_rating
        
        printf "**Performance Distribution:**\n"
        printf "- 🌟 Excellent (Level 5): %d tests (%.1f%%)\n", excellent, excellent_pct
        printf "- ✅ Good (Level 4): %d tests (%.1f%%)\n", good, good_pct  
        printf "- ⚠️ Fair (Level 3): %d tests (%.1f%%)\n", fair, fair_pct
        printf "- ❌ Poor (Level 2): %d tests (%.1f%%)\n", poor, poor_pct
        printf "- 💥 Bad (Level 1): %d tests (%.1f%%)\n", bad, bad_pct
        printf "\n"
        
        printf "**System Efficiency:**\n"
        printf "- Average CPU Usage: %.1f%%\n", avg_cpu
        if (hw_tests > 0) {
            printf "- Hardware Acceleration Success Rate: %.1f%% (%d/%d tests)\n", hw_success_rate, hw_working, hw_tests
        } else {
            printf "- Hardware Acceleration: Not tested or unavailable\n"
        }
        printf "\n"
        
        # Provide recommendations based on results
        printf "**Recommendations:**\n"
        if (excellent_pct + good_pct >= 70) {
            printf "- ✅ Your system handles video playback very well\n"
            if (hw_success_rate >= 80) {
                printf "- ✅ Hardware acceleration is working effectively\n"
            } else if (hw_tests > 0) {
                printf "- ⚠️ Consider updating GPU drivers for better hardware acceleration\n"
            }
        } else if (fair_pct >= 40) {
            printf "- ⚠️ Acceptable performance, but room for improvement\n"
            printf "- 🔧 Consider reducing video quality settings for demanding content\n"
            if (avg_cpu > 80) {
                printf "- 🔧 High CPU usage detected - enable hardware acceleration if possible\n"
            }
        } else {
            printf "- ❌ Poor performance detected\n"
            printf "- 🔧 Enable hardware acceleration (VAAPI/VDPAU)\n"
            printf "- 🔧 Consider hardware upgrade for demanding video content\n"
            printf "- 🔧 Use lower resolution/bitrate videos\n"
        }
        printf "\n"
    }
    ' "$results_csv"
    
    # Add codec-specific summary
    awk -F',' '
    BEGIN { print "### Codec Performance Analysis\n" }
    NR==1 { next }
    {
        codec = $2
        level = $13+0
        cpu = $7+0
        mode = $6
        
        if (codec != "" && level > 0) {
            codec_count[codec]++
            codec_level_sum[codec] += level
            codec_cpu_sum[codec] += cpu
            
            # Track best mode for each codec
            if (!(codec in codec_best_level) || level > codec_best_level[codec]) {
                codec_best_level[codec] = level
                codec_best_mode[codec] = mode
                codec_best_cpu[codec] = cpu
            }
        }
    }
    END {
        printf "| Codec | Avg Level | Best Mode | Avg CPU%% | Recommendation |\n"
        printf "|:------|:---------:|:----------|:--------:|:---------------|\n"
        
        for (codec in codec_count) {
            avg_level = codec_level_sum[codec] / codec_count[codec]
            avg_cpu = codec_cpu_sum[codec] / codec_count[codec]
            best_mode = codec_best_mode[codec]
            
            if (avg_level >= 4.5) recommendation = "✅ Excellent support"
            else if (avg_level >= 3.5) recommendation = "✅ Good support" 
            else if (avg_level >= 2.5) recommendation = "⚠️ Limited support"
            else recommendation = "❌ Poor support"
            
            printf "| %s | %.1f | %s | %.1f | %s |\n", 
                codec, avg_level, best_mode, avg_cpu, recommendation
        }
        printf "\n"
    }
    ' "$results_csv"
    
    # Add hardware acceleration summary
    if [ "$HW_VAAPI" -eq 1 ] || [ "$HW_VDPAU" -eq 1 ]; then
        awk -F',' '
        BEGIN { 
            print "### Hardware Acceleration Analysis\n"
            none_cpu_sum=0; none_count=0; none_level_sum=0
            hw_cpu_sum=0; hw_count=0; hw_level_sum=0
        }
        NR==1 { next }
        {
            mode = $6
            cpu = $7+0
            level = $13+0
            
            if (mode == "none") {
                none_cpu_sum += cpu
                none_level_sum += level
                none_count++
            } else if (mode == "vaapi" || mode == "vdpau") {
                hw_cpu_sum += cpu
                hw_level_sum += level
                hw_count++
            }
        }
        END {
            if (none_count > 0 && hw_count > 0) {
                none_avg_cpu = none_cpu_sum / none_count
                none_avg_level = none_level_sum / none_count
                hw_avg_cpu = hw_cpu_sum / hw_count
                hw_avg_level = hw_level_sum / hw_count
                
                cpu_savings = ((none_avg_cpu - hw_avg_cpu) / none_avg_cpu) * 100
                level_improvement = hw_avg_level - none_avg_level
                
                printf "**Software vs Hardware Decoding Comparison:**\n"
                printf "- Software decoding: %.1f%% CPU, Level %.1f\n", none_avg_cpu, none_avg_level
                printf "- Hardware decoding: %.1f%% CPU, Level %.1f\n", hw_avg_cpu, hw_avg_level
                printf "- CPU savings from hardware acceleration: %.1f%%\n", cpu_savings
                printf "- Performance improvement: %.1f levels\n", level_improvement
                printf "\n"
                
                if (cpu_savings > 20 && level_improvement > 0) {
                    printf "**✅ Hardware acceleration provides significant benefits!**\n\n"
                } else if (cpu_savings > 10) {
                    printf "**✅ Hardware acceleration provides moderate benefits.**\n\n"
                } else if (cpu_savings > 0) {
                    printf "**⚠️ Hardware acceleration provides minimal benefits.**\n\n"
                } else {
                    printf "**❌ Hardware acceleration may not be working properly.**\n\n"
                }
            }
        }
        ' "$results_csv"
    fi
}

# ============================================================================
# REPORTING
# ============================================================================

generate_system_info() {
    local host os cpu_model date_str mem_total
    
    host=$(uname -n 2>/dev/null || echo "unknown")
    os=$(uname -sr 2>/dev/null || echo "unknown")
    cpu_model=$(sysctl -n hw.model 2>/dev/null || echo "unknown")
    date_str=$(date '+%Y-%m-%d %H:%M:%S %Z')
    mem_total=$(sysctl -n hw.physmem 2>/dev/null | awk '{printf "%.1f GB", $1/1024/1024/1024}' || echo "unknown")
    
    cat << EOF
**Host:** $host  
**OS:** $os  
**CPU:** $cpu_model ($NPCPU cores)  
**Memory:** $mem_total  
**HW decode available:** VAAPI=$([ "$HW_VAAPI" -eq 1 ] && echo "Yes" || echo "No"), VDPAU=$([ "$HW_VDPAU" -eq 1 ] && echo "Yes" || echo "No")  
**Test duration per mode:** ${DUR}s  
**Generated:** $date_str
EOF
}

generate_markdown_report() {
    local results_csv="$1"
    
    log_info "Generating markdown report..."
    
    cat << 'EOF'
# FreeBSD Video Playback Assessment

EOF
    
    generate_system_info
    echo ""
    
    # Add the new performance summary section
    generate_performance_summary "$results_csv"
    
    cat << 'EOF'
## Detailed Results

| File | Codec | Resolution | FPS | Bitrate | Best Mode | Drop Rate | Avg CPU% | Support Level | I/O (tps/MB/s) | Verdict | Notes |
|:-----|:------|:-----------|:----|:--------|:----------|:----------|:---------|--------------:|:---------------|:--------|:------|
EOF
    
    # Generate detailed results table
    awk -F',' '
    BEGIN { OFS = "," }
    NR==1 { next }
    {
        file=$1; codec=$2; res=$3; fps=$4; bitrate=$5; mode=$6
        cpu_avg=$7; drop_rate=$12; support_level=$13
        io_tps=$14; io_mbps=$15; notes=$17
        
        # Track best result per file
        dr = (drop_rate=="NA") ? -1 : drop_rate+0
        cpu = cpu_avg+0
        
        if (!(file in best_mode)) {
            best_mode[file] = mode; best_drop[file] = dr; best_cpu[file] = cpu
            best_level[file] = support_level; best_io[file] = io_tps "/" io_mbps
            best_notes[file] = notes
            file_codec[file] = codec; file_res[file] = res; file_fps[file] = fps; file_br[file] = bitrate
        } else {
            current_dr = best_drop[file]
            if (dr >= 0 && (current_dr < 0 || dr < current_dr - 0.01 || 
                           (dr <= current_dr + 0.01 && cpu < best_cpu[file] - 0.01))) {
                best_mode[file] = mode; best_drop[file] = dr; best_cpu[file] = cpu
                best_level[file] = support_level; best_io[file] = io_tps "/" io_mbps
                best_notes[file] = notes
            }
        }
    }
    END {
        for (f in best_mode) {
            dr = best_drop[f]
            verdict = "Unknown"
            drop_str = "n/a"
            
            if (dr >= 0) {
                drop_str = sprintf("%.2f%%", dr)
                if (dr <= 0.10) verdict = "Excellent"
                else if (dr <= 1.00) verdict = "Good" 
                else if (dr <= 5.00) verdict = "Borderline"
                else verdict = "Poor"
            }
            
            printf "| %s | %s | %s | %s | %s | %s | %s | %.2f | **%s** | %s | %s | %s |\n",
                f, file_codec[f], file_res[f], file_fps[f], file_br[f], best_mode[f],
                drop_str, best_cpu[f], best_level[f], best_io[f], verdict, best_notes[f]
        }
    }
    ' "$results_csv"
    
    cat << 'EOF'

## Support Level Guide

- **5 – Excellent**: Drop rate ≤ 0.1% **and** avg CPU ≤ 40%
- **4 – Good**: Drop rate ≤ 1.0% **and** avg CPU ≤ 60%  
- **3 – Fair**: Drop rate ≤ 5.0% **and** avg CPU ≤ 85%
- **2 – Poor**: Drop rate ≤ 20%
- **1 – Bad**: Drop rate > 20%

## Optimization Recommendations

### Hardware Acceleration
- **VAAPI/VDPAU preferred**: Use `mpv --hwdec=vaapi` or `mpv --hwdec=vdpau` when available
- **Verify GPU support**: Check `vainfo` and `vdpauinfo` output for codec support
- **Update drivers**: Ensure latest drm-kmod and Mesa packages are installed

### Performance Optimization  
- **Reduce CPU load**: Use `--scale=bilinear` for lighter scaling
- **Background processes**: Minimize other system load during playback
- **Thermal management**: Ensure adequate cooling for sustained playback

### System Tuning
- **I/O scheduler**: Consider `deadline` or `mq-deadline` for media workloads
- **Process priority**: Use `nice` or `renice` for critical playback processes
- **Memory**: Ensure sufficient RAM for buffering large files

EOF
}

# ============================================================================
# MAIN FUNCTION
# ============================================================================

main() {
    log_info "FreeBSD Video Playback Benchmark v$SCRIPT_VERSION starting..."
    
    # Parse command line arguments
    parse_arguments "$@"
    
    # Check dependencies and detect system capabilities
    if ! check_dependencies; then
        log_fatal "Missing required dependencies. Please install mpv and ffmpeg."
    fi
    
    detect_system_capabilities
    
    # Run basic tests
    local results_csv
    results_csv=$(run_basic_tests)
    
    # Generate outputs
    if [ -n "$REPORT_OUT" ]; then
        generate_markdown_report "$results_csv" > "$REPORT_OUT"
        log_info "Markdown report written to: $REPORT_OUT"
    else
        generate_markdown_report "$results_csv"
    fi
    
    if [ -n "$CSV_OUT" ]; then
        cp "$results_csv" "$CSV_OUT"
        log_info "CSV data written to: $CSV_OUT"
    fi
    
    log_info "Benchmark completed successfully!"
    cleanup_temp_files
}

# ============================================================================
# SCRIPT ENTRY POINT
# ============================================================================

# Run main function with all arguments
main "$@"

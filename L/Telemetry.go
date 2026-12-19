package L

import (
	"os"
	"strconv"
	"strings"
	"time"
)

// CpuMeter stores caller-owned CPU sampling state. Its zero value is ready to
// use; keep one meter per independently sampled stream.
type CpuMeter struct {
	previousTotal  int64
	previousIdle   int64
	lastCallSecond int64
	cachedPercent  float64
	hasBaseline    bool
	hasCached      bool
}

// legacyCPUMeter backs the no-argument compatibility sampler in Log.go.
var legacyCPUMeter CpuMeter

// RamMeter stores caller-owned memory sampling state. Its zero value is ready
// to use; keep one meter per independently sampled stream.
type RamMeter struct {
	lastCallSecond int64
	cachedPercent  float64
	hasCached      bool
}

// PercentCPUFromStat computes CPU utilization from an aggregate Linux
// /proc/stat snapshot. The first valid snapshot establishes the baseline and
// returns zero; later calls return busy CPU percentage since the previous one.
func PercentCPUFromStat(meter *CpuMeter, stat string) float64 {
	if meter == nil {
		return -1
	}
	counters, ok := parseCPUStatCounters(stat)
	if !ok {
		return -1
	}
	return percentCPUFromCounters(meter, counters)
}

func parseCPUStatCounters(stat string) ([8]int64, bool) {
	var parsed [8]int64
	line, _, hasNewline := strings.Cut(stat, "\n")
	if !hasNewline {
		line = stat
	}
	fields := strings.Fields(line)
	if len(fields) < 5 || fields[0] != "cpu" {
		return parsed, false
	}

	counters := len(fields) - 1
	if counters > 8 {
		counters = 8
	}
	for index := 0; index < counters; index++ {
		value, err := strconv.ParseInt(fields[index+1], 10, 64)
		if err != nil || value < 0 {
			return parsed, false
		}
		parsed[index] = value
	}
	return parsed, true
}

func percentCPUFromCounters(meter *CpuMeter, counters [8]int64) float64 {
	var total, idle int64
	for index, value := range counters {
		total += value
		if index == 3 || index == 4 {
			idle += value
		}
	}
	if !meter.hasBaseline {
		meter.previousTotal = total
		meter.previousIdle = idle
		meter.hasBaseline = true
		return 0
	}

	totalDelta := total - meter.previousTotal
	idleDelta := idle - meter.previousIdle
	meter.previousTotal = total
	meter.previousIdle = idle
	if totalDelta <= 0 || idleDelta < 0 || idleDelta > totalDelta {
		return -1
	}
	return float64(totalDelta-idleDelta) * 100 / float64(totalDelta)
}

// percentCPUFromStatAndMirror updates the legacy exported counter snapshots
// while using the same aggregate counter math as PercentCPUFromStat.
func percentCPUFromStatAndMirror(meter *CpuMeter, stat string) float64 {
	if meter == nil {
		return -1
	}
	counters, ok := parseCPUStatCounters(stat)
	if !ok {
		return -1
	}
	CPU_STAT2 = counters[0]
	CPU_STAT4 = counters[2]
	CPU_STAT5 = counters[3]
	LAST_STAT7 = counters[6]
	return percentCPUFromCounters(meter, counters)
}

// PercentCPUWithMeter samples aggregate Linux CPU counters with caller-owned
// state. Repeated calls in one wall-clock second return the cached value.
func PercentCPUWithMeter(meter *CpuMeter) float64 {
	if meter == nil {
		return -1
	}
	nowSecond := time.Now().Unix()
	if meter.hasCached && nowSecond <= meter.lastCallSecond {
		return meter.cachedPercent
	}
	stat, err := os.ReadFile("/proc/stat")
	if err != nil {
		return -1
	}
	percent := PercentCPUFromStat(meter, string(stat))
	if percent >= 0 {
		meter.lastCallSecond = nowSecond
		meter.cachedPercent = percent
		meter.hasCached = true
	}
	return percent
}

// PercentRAMFromMemInfo computes used memory percentage from a Linux
// /proc/meminfo snapshot using MemTotal and MemAvailable fields.
func PercentRAMFromMemInfo(meminfo string) float64 {
	totalKiB, availableKiB := int64(-1), int64(-1)
	for _, line := range strings.Split(meminfo, "\n") {
		colon := strings.IndexByte(line, ':')
		if colon < 0 {
			continue
		}
		fields := strings.Fields(line[colon+1:])
		if len(fields) == 0 {
			continue
		}
		value, err := strconv.ParseInt(fields[0], 10, 64)
		if err != nil {
			continue
		}
		switch strings.TrimSpace(line[:colon]) {
		case "MemTotal":
			totalKiB = value
		case "MemAvailable":
			availableKiB = value
		}
	}
	if totalKiB <= 0 || availableKiB < 0 || availableKiB > totalKiB {
		return -1
	}
	total, available := float64(totalKiB), float64(availableKiB)
	return (total - available) / total * 100
}

// PercentRAMFromMemInfoCached applies a deterministic one-second cache to an
// existing /proc/meminfo snapshot. Failed samples do not poison the cache.
func PercentRAMFromMemInfoCached(meter *RamMeter, nowSecond int64, meminfo string) float64 {
	if meter == nil {
		return -1
	}
	if meter.hasCached && nowSecond <= meter.lastCallSecond {
		return meter.cachedPercent
	}
	percent := PercentRAMFromMemInfo(meminfo)
	if percent >= 0 {
		meter.lastCallSecond = nowSecond
		meter.cachedPercent = percent
		meter.hasCached = true
	}
	return percent
}

// PercentRAMCached samples memory usage and caches successful readings for
// one wall-clock second using caller-owned state.
func PercentRAMCached(meter *RamMeter) float64 {
	if meter == nil {
		return -1
	}
	nowSecond := time.Now().Unix()
	if meter.hasCached && nowSecond <= meter.lastCallSecond {
		return meter.cachedPercent
	}
	meminfo, err := os.ReadFile("/proc/meminfo")
	if err != nil {
		return -1
	}
	return PercentRAMFromMemInfoCached(meter, nowSecond, string(meminfo))
}

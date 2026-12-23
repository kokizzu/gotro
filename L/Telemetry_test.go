package L

import "testing"

func TestPercentCPUFromStatParity(t *testing.T) {
	var meter CpuMeter
	if got := PercentCPUFromStat(&meter, "cpu 100 0 30 800 20 0 0 0 90 0\n"); got != 0 {
		t.Fatalf("first CPU sample = %v, want baseline 0", got)
	}
	if got := PercentCPUFromStat(&meter, "cpu 110 0 35 830 25 0 0 0 190 0\n"); got != 30 {
		t.Fatalf("second CPU sample = %v, want 30", got)
	}
	if got := PercentCPUFromStat(&meter, "cpu 1 2\n"); got != -1 {
		t.Fatalf("malformed CPU sample = %v, want -1", got)
	}
	if got := PercentCPUFromStat(&meter, "cpu 1 2 bad 4 5\n"); got != -1 {
		t.Fatalf("invalid CPU counter sample = %v, want -1", got)
	}
}

func TestPercentCPUFromStatKeepsBaselineAfterCounterWrap(t *testing.T) {
	var meter CpuMeter
	if got := PercentCPUFromStat(&meter, "cpu 9223372036854775807 0 0 0 0 0 0 0\n"); got != 0 {
		t.Fatalf("first CPU sample = %v, want baseline 0", got)
	}
	if got := PercentCPUFromStat(&meter, "cpu 9223372036854775807 0 0 0 0 0 0 2\n"); got != 100 {
		t.Fatalf("wrapped CPU sample = %v, want 100", got)
	}
	if got := PercentCPUFromStat(&meter, "cpu 9223372036854775807 0 0 0 0 0 0 4\n"); got != 100 {
		t.Fatalf("sample after counter wrap = %v, want 100", got)
	}
}

func TestLegacyPercentCPUFromStatParityAndState(t *testing.T) {
	previousCPUStat2, previousCPUStat4, previousCPUStat5, previousLastStat7 := CPU_STAT2, CPU_STAT4, CPU_STAT5, LAST_STAT7
	t.Cleanup(func() {
		CPU_STAT2, CPU_STAT4, CPU_STAT5, LAST_STAT7 = previousCPUStat2, previousCPUStat4, previousCPUStat5, previousLastStat7
	})

	var meter CpuMeter
	first := "cpu 100 0 30 800 20 0 0 5 90 0\n"
	if got := percentCPUFromStatAndMirror(&meter, first); got != 0 {
		t.Fatalf("first legacy CPU sample = %v, want baseline 0", got)
	}
	second := "cpu 115 0 35 870 20 0 15 0 190 0\n"
	if got := percentCPUFromStatAndMirror(&meter, second); got != 30 {
		t.Fatalf("second legacy CPU sample = %v, want 30", got)
	}
	if CPU_STAT2 != 115 || CPU_STAT4 != 35 || CPU_STAT5 != 870 || LAST_STAT7 != 15 {
		t.Fatalf("legacy CPU snapshot fields = %d/%d/%d/%d, want 115/35/870/15", CPU_STAT2, CPU_STAT4, CPU_STAT5, LAST_STAT7)
	}
}

func TestPercentRAMFromMemInfoAndCacheParity(t *testing.T) {
	first := "MemFree: 10 kB\nMemAvailable: 25 kB\nMemTotal: 100 kB\n"
	if got := PercentRAMFromMemInfo(first); got != 75 {
		t.Fatalf("PercentRAMFromMemInfo() = %v, want 75", got)
	}
	if got := PercentRAMFromMemInfo("MemTotal: invalid kB\nMemAvailable: 25 kB\n"); got != -1 {
		t.Fatalf("invalid MemTotal result = %v, want -1", got)
	}
	if got := PercentRAMFromMemInfo("MemAvailable: 101 kB\nMemTotal: 100 kB\n"); got != -1 {
		t.Fatalf("over-total MemAvailable result = %v, want -1", got)
	}

	var meter RamMeter
	if got := PercentRAMFromMemInfoCached(&meter, 10, first); got != 75 {
		t.Fatalf("first cached RAM sample = %v, want 75", got)
	}
	if got := PercentRAMFromMemInfoCached(&meter, 10, "MemTotal: 200 kB\nMemAvailable: 50 kB\n"); got != 75 {
		t.Fatalf("same-second cached RAM sample = %v, want 75", got)
	}
	if got := PercentRAMFromMemInfoCached(&meter, 11, "MemTotal: 100 kB\nMemAvailable: 50 kB\n"); got != 50 {
		t.Fatalf("next-second cached RAM sample = %v, want 50", got)
	}
	if got := PercentRAMFromMemInfoCached(&meter, 12, "MemTotal: invalid kB\n"); got != -1 {
		t.Fatalf("invalid cached RAM sample = %v, want -1", got)
	}
	if got := PercentRAMFromMemInfoCached(&meter, 12, "MemTotal: 200 kB\nMemAvailable: 100 kB\n"); got != 50 {
		t.Fatalf("recovered cached RAM sample = %v, want 50", got)
	}
}

func TestPercentRAMFromMemInfoCacheBeforeEpoch(t *testing.T) {
	var meter RamMeter
	if got := PercentRAMFromMemInfoCached(&meter, -2, "MemTotal: 100 kB\nMemAvailable: 25 kB\n"); got != 75 {
		t.Fatalf("first pre-epoch RAM sample = %v, want 75", got)
	}
	if got := PercentRAMFromMemInfoCached(&meter, -2, "MemTotal: 100 kB\nMemAvailable: 50 kB\n"); got != 75 {
		t.Fatalf("same-second pre-epoch RAM sample = %v, want cached 75", got)
	}
	if got := PercentRAMFromMemInfoCached(&meter, -1, "MemTotal: 100 kB\nMemAvailable: 50 kB\n"); got != 50 {
		t.Fatalf("next pre-epoch RAM sample = %v, want 50", got)
	}
}

func TestPercentResourceMetersReadSystem(t *testing.T) {
	var cpuMeter CpuMeter
	if got := PercentCPUWithMeter(&cpuMeter); got < -1 || got > 100 {
		t.Fatalf("PercentCPUWithMeter() = %v, want -1..100", got)
	}
	var ramMeter RamMeter
	if got := PercentRAMCached(&ramMeter); got < -1 || got > 100 {
		t.Fatalf("PercentRAMCached() = %v, want -1..100", got)
	}
}

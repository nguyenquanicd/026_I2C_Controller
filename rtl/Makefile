SHELL := /bin/bash

###############################################################################
# Paths
###############################################################################
LOGICAL_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
I2C_PATH    := $(abspath $(LOGICAL_DIR)/..)
BUS_PATH    := $(abspath $(I2C_PATH)/../bus)
IO_PAD_PATH := $(abspath $(I2C_PATH)/../io_pad)
SIM_DIR     ?= $(I2C_PATH)/verification/sim
LINT_DIR    ?= $(I2C_PATH)/lint

export I2C_PATH BUS_PATH IO_PAD_PATH

###############################################################################
# RTL and wrapper generation
###############################################################################
TOP              ?= m_legacy_i2c_wrap
FILELIST         ?= $(LOGICAL_DIR)/filelist.f
EMACS            ?= emacs
EMACS_FLAGS      ?= --batch --no-site-file --no-init-file
WRAPPER_TEMPLATE := $(LOGICAL_DIR)/emacs/m_legacy_i2c_wrap.sv
WRAPPER          := $(LOGICAL_DIR)/m_legacy_i2c_wrap.sv
WRAPPER_CHECK    := $(LOGICAL_DIR)/.m_legacy_i2c_wrap.check.sv

###############################################################################
# VCS compile
###############################################################################
VCS         ?= vcs
BUILD_DIR   ?= $(SIM_DIR)/build
LOG_DIR     ?= $(SIM_DIR)/logs
SIMV        ?= $(BUILD_DIR)/m_legacy_i2c_wrap_simv
COMPILE_LOG ?= $(LOG_DIR)/compile.log
SMOKE_TOP         ?= i2c_smoke_tb
SMOKE_TB          ?= $(SIM_DIR)/i2c_smoke_tb.sv
SMOKE_SIMV        ?= $(BUILD_DIR)/i2c_smoke_simv
SMOKE_COMPILE_LOG ?= $(LOG_DIR)/smoke_compile.log
SMOKE_RUN_LOG     ?= $(LOG_DIR)/smoke_run.log
BUS_TEST_TOP         ?= i2c_bus_tb
BUS_TEST_FILELIST    ?= $(SIM_DIR)/testbench/i2c_bus.f
BUS_TEST_SIMV        ?= $(BUILD_DIR)/i2c_bus_simv
BUS_TEST_COMPILE_LOG ?= $(LOG_DIR)/bus_compile.log
BUS_TEST_RUN_LOG     ?= $(LOG_DIR)/bus_run.log
PAD_TEST_TOP         ?= i2c_pad_tb
PAD_TEST_FILELIST    ?= $(SIM_DIR)/testbench/i2c_pad.f
PAD_TEST_SIMV        ?= $(BUILD_DIR)/i2c_pad_simv
PAD_TEST_COMPILE_LOG ?= $(LOG_DIR)/pad_compile.log
PAD_TEST_RUN_LOG     ?= $(LOG_DIR)/pad_run.log
DMA_CDC_TB          ?= $(SIM_DIR)/testbench/i2c_dma_cdc_tb.sv
DMA_CDC_SIMV        ?= $(BUILD_DIR)/i2c_dma_cdc_simv
DMA_CDC_COMPILE_LOG ?= $(LOG_DIR)/dma_cdc_compile.log
DMA_CDC_RUN_LOG     ?= $(LOG_DIR)/dma_cdc_run.log

VCS_OPTS ?= -full64 \
	-sverilog \
	+v2k \
	-timescale=1ns/1ps \
	+lint=all \
	-debug_access+all \
	-kdb \
	-Mdir=$(BUILD_DIR)/csrc

###############################################################################
# SpyGlass lint
###############################################################################
LINT_RUN_SCRIPT ?= $(LINT_DIR)/scripts/run_lint.sh

.PHONY: all help check_paths gen-wrapper check-wrapper \
	comp compile smoke bus_comp bus_test pad_comp pad_test dma_cdc_test lint clean_vcs clean_lint clean

all: comp lint

help:
	@echo "Available targets:"
	@echo "  make gen-wrapper  - Generate logical/m_legacy_i2c_wrap.sv from emacs template"
	@echo "  make check-wrapper - Check that the generated wrapper is current"
	@echo "  make comp         - Compile and elaborate I2C RTL with VCS"
	@echo "  make smoke        - Run the self-checking I2C RTL smoke test"
	@echo "  make bus_comp     - Compile CPU-facing AXI/PERIBUS_1/I2C test"
	@echo "  make bus_test     - Run CPU-facing AXI/PERIBUS_1/I2C test"
	@echo "  make pad_comp     - Compile APB/I2C/IOSEL_1/PHY1 test"
	@echo "  make pad_test     - Run APB/I2C/IOSEL_1/PHY1 test"
	@echo "  make dma_cdc_test - Run independent-clock I2C DMA handshake test"
	@echo "  make lint         - Run SpyGlass RTL lint"
	@echo "  make clean_vcs    - Remove VCS-generated output"
	@echo "  make clean_lint   - Remove SpyGlass-generated output"
	@echo "  make clean        - Remove all generated output"

check_paths:
	@if [ ! -f "$(FILELIST)" ]; then \
		echo "ERROR: file list not found: $(FILELIST)"; \
		exit 1; \
	fi
	@if [ ! -f "$(WRAPPER_TEMPLATE)" ]; then \
		echo "ERROR: wrapper template not found: $(WRAPPER_TEMPLATE)"; \
		exit 1; \
	fi
	@echo "I2C_PATH = $(I2C_PATH)"
	@echo "FILELIST = $(FILELIST)"
	@echo "TOP      = $(TOP)"

###############################################################################
# Emacs Verilog-mode AUTO generation
###############################################################################
gen-wrapper: check_paths
	cp "$(WRAPPER_TEMPLATE)" "$(WRAPPER)"
	$(EMACS) $(EMACS_FLAGS) "$(WRAPPER)" \
		-f verilog-batch-delete-auto \
		-f verilog-batch-auto
	@if grep -n "AUTO ERROR" "$(WRAPPER)"; then \
		echo "ERROR: Emacs generated AUTO ERROR markers"; \
		exit 1; \
	fi

check-wrapper: check_paths
	cp "$(WRAPPER_TEMPLATE)" "$(WRAPPER_CHECK)"
	$(EMACS) $(EMACS_FLAGS) "$(WRAPPER_CHECK)" \
		-f verilog-batch-delete-auto \
		-f verilog-batch-auto
	@if grep -n "AUTO ERROR" "$(WRAPPER_CHECK)"; then \
		rm -f "$(WRAPPER_CHECK)"; \
		echo "ERROR: Emacs generated AUTO ERROR markers"; \
		exit 1; \
	fi
	@diff -u "$(WRAPPER)" "$(WRAPPER_CHECK)"; rc=$$?; \
		rm -f "$(WRAPPER_CHECK)"; \
		if [ $$rc -ne 0 ]; then \
			echo "ERROR: generated wrapper is stale; run make gen-wrapper"; \
			exit $$rc; \
		fi

###############################################################################
# Compile and lint
###############################################################################
$(BUILD_DIR) $(LOG_DIR):
	mkdir -p "$@"

comp compile: check-wrapper $(BUILD_DIR) $(LOG_DIR)
	@echo "[VCS] Compiling $(TOP)"
	cd "$(SIM_DIR)" && env I2C_PATH="$(I2C_PATH)" \
		$(VCS) $(VCS_OPTS) \
		-file "$(FILELIST)" \
		-top "$(TOP)" \
		-o "$(SIMV)" \
		-l "$(COMPILE_LOG)"
	@echo "[VCS] Compile log: $(COMPILE_LOG)"

smoke: check-wrapper $(BUILD_DIR) $(LOG_DIR)
	@echo "[VCS] Compiling $(SMOKE_TOP)"
	cd "$(SIM_DIR)" && env I2C_PATH="$(I2C_PATH)" \
		$(VCS) $(VCS_OPTS) \
		-file "$(FILELIST)" \
		"$(SMOKE_TB)" \
		-top "$(SMOKE_TOP)" \
		-o "$(SMOKE_SIMV)" \
		-l "$(SMOKE_COMPILE_LOG)"
	@echo "[VCS] Running $(SMOKE_TOP)"
	cd "$(SIM_DIR)" && "$(SMOKE_SIMV)" -l "$(SMOKE_RUN_LOG)"
	@echo "[VCS] Smoke log: $(SMOKE_RUN_LOG)"

bus_comp: check-wrapper $(BUILD_DIR) $(LOG_DIR)
	@echo "[VCS] Compiling $(BUS_TEST_TOP)"
	cd "$(SIM_DIR)" && $(VCS) $(filter-out -Mdir=%,$(VCS_OPTS)) \
		-Mdir=$(BUILD_DIR)/csrc_bus \
		+incdir+$(SIM_DIR)/testbench \
		-file "$(BUS_TEST_FILELIST)" \
		-top "$(BUS_TEST_TOP)" \
		-o "$(BUS_TEST_SIMV)" \
		-l "$(BUS_TEST_COMPILE_LOG)"

bus_test: bus_comp
	@echo "[VCS] Running $(BUS_TEST_TOP)"
	cd "$(SIM_DIR)" && "$(BUS_TEST_SIMV)" -l "$(BUS_TEST_RUN_LOG)"

pad_comp: check-wrapper $(BUILD_DIR) $(LOG_DIR)
	@echo "[VCS] Compiling $(PAD_TEST_TOP)"
	cd "$(SIM_DIR)" && $(VCS) $(filter-out -Mdir=%,$(VCS_OPTS)) \
		-Mdir=$(BUILD_DIR)/csrc_pad \
		+incdir+$(SIM_DIR)/testbench \
		-file "$(PAD_TEST_FILELIST)" \
		-top "$(PAD_TEST_TOP)" \
		-o "$(PAD_TEST_SIMV)" \
		-l "$(PAD_TEST_COMPILE_LOG)"

pad_test: pad_comp
	@echo "[VCS] Running $(PAD_TEST_TOP)"
	cd "$(SIM_DIR)" && "$(PAD_TEST_SIMV)" -l "$(PAD_TEST_RUN_LOG)"

dma_cdc_test: $(BUILD_DIR) $(LOG_DIR)
	@echo "[VCS] Compiling independent-clock I2C DMA CDC test"
	cd "$(SIM_DIR)" && $(VCS) $(filter-out -Mdir=%,$(VCS_OPTS)) \
		-Mdir=$(BUILD_DIR)/csrc_dma_cdc \
		"$(LOGICAL_DIR)/m_legacy_i2c_dma_cdc.sv" "$(DMA_CDC_TB)" \
		-top i2c_dma_cdc_tb -o "$(DMA_CDC_SIMV)" \
		-l "$(DMA_CDC_COMPILE_LOG)"
	@echo "[VCS] Running independent-clock I2C DMA CDC test"
	cd "$(SIM_DIR)" && "$(DMA_CDC_SIMV)" -l "$(DMA_CDC_RUN_LOG)"

lint: check-wrapper
	@echo "[LINT] Running SpyGlass for $(TOP)"
	@cd "$(LINT_DIR)" && env I2C_PATH="$(I2C_PATH)" \
		bash "$(LINT_RUN_SCRIPT)"

###############################################################################
# Cleanup
###############################################################################
clean_vcs:
	@echo "[VCS] Removing generated output"
	rm -rf "$(BUILD_DIR)" "$(LOG_DIR)"

clean_lint:
	@echo "[LINT] Removing generated output"
	@find "$(LINT_DIR)/work" -mindepth 1 -exec rm -rf {} + 2>/dev/null || true
	@find "$(LINT_DIR)/out" -mindepth 1 -exec rm -rf {} + 2>/dev/null || true
	@find "$(LINT_DIR)/logs" -mindepth 1 -exec rm -rf {} + 2>/dev/null || true
	@find "$(LINT_DIR)/reports" -mindepth 1 -exec rm -rf {} + 2>/dev/null || true

clean: clean_vcs clean_lint
	@rm -f "$(WRAPPER_CHECK)"

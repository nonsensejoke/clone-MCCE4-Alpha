CC      = gcc -fcommon
#CC      = x86_64-linux-gnu-gcc
CC2     = g++ -std=c++11 -fcommon
#CC2     = x86_64-linux-gnu-g++

LDIR    = lib
DEPS    = $(LDIR)/mcce.h
LIB     = $(LDIR)/mcce.a
AR      = ar
ARFLAGS = rvs
STEP6   = $(LDIR)/analysis_adv.o

SRC     = $(wildcard $(LDIR)/*.c)
OBJ     = $(SRC:.c=.o)

BIN     = bin
DELPHI  = $(BIN)/delphi
MCCE    = $(BIN)/mcce

# default: Build mcce
default: $(MCCE)

.PHONY: ngpb

# mcce: Build mcce only
mcce: $(MCCE)

# delphi: Build delphi only
delphi: $(DELPHI)

# ngpb: NGPB is a native executable built with
# ngpb_native/build_ngpb.sh (default install: /opt/ngpb/bin/ngpb; override with PREFIX=...).
# This target only checks that it is available (NGPB_EXE, or 'ngpb' on PATH).
NGPB_BUILD_SCRIPT ?= ngpb_native/build_ngpb.sh
ngpb:
	@if [ -n "$$NGPB_EXE" ] && command -v "$$NGPB_EXE" >/dev/null 2>&1; then \
		echo "ngpb: using NGPB_EXE=$$NGPB_EXE"; \
	elif [ -z "$$NGPB_EXE" ] && command -v ngpb >/dev/null 2>&1; then \
		echo "ngpb: found $$(command -v ngpb)"; \
	else \
		echo "ngpb not found (set NGPB_EXE or add ngpb to PATH)."; \
		echo "Build it natively with: bash $(NGPB_BUILD_SCRIPT)  [PREFIX=/opt/ngpb]"; \
		exit 1; \
	fi

CURRENT_DIR_NAME := $(notdir $(CURDIR))
ifeq ($(CURRENT_DIR_NAME), MCCE4)
# If the current directory is MCCE4, define 'born' and include it in 'all'
# born_radii
born:
	ml_pbs.py train ml_trainingset/local_density.csv
	mv born_radius_model.pkl $(BIN)/

all: $(MCCE) $(DELPHI) ngpb born
else
# Otherwise, 'born' is not defined, and 'all' does not include it
all: $(MCCE) $(DELPHI) ngpb
endif

# bin/mcce = core solver
$(MCCE): mcce.c $(LIB) $(DEPS) $(STEP6)
	$(CC2) -o $(MCCE) mcce.c $(STEP6) $(LIB) -lm

$(STEP6): lib/analysis_adv.cpp $(DEPS)
	cd $(LDIR) && $(CC2) -c -o analysis_adv.o ../lib/analysis_adv.cpp $(CFLAGS)

$(LIB): $(OBJ)
	cd $(LDIR) && $(AR) $(ARFLAGS) mcce.a *.o

$(LDIR)/%.o: $(LDIR)/%.c $(DEPS)
	$(CC) -c -o $@ $< $(CFLAGS)

# bin/delphi = copied after external build
$(DELPHI): $(LDIR)/delphi/delphi
	cp $(LDIR)/delphi/delphi $(DELPHI)

$(LDIR)/delphi/delphi:
	$(MAKE) -C $(LDIR)/delphi

# Clean
clean:
	-rm -f $(MCCE) $(DELPHI) $(LIB) $(LDIR)/*.o
	$(MAKE) clean -C $(LDIR)/delphi

cleanbin/mcce:
	-rm -f $(MCCE) $(DELPHI) $(LIB) $(LDIR)/*.o
	$(MAKE) clean -C $(LDIR)/delphi

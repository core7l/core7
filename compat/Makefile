# core7 BSD compatibility library
#
#   make            build build/libbsdcompat.a
#   make check      build and run the compat self-tests
#   make clean      remove objects and the archive

CORE7_ROOT ?= $(abspath ..)
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CC := $(CORE7_CC)
AR := $(CORE7_AR)
CFLAGS ?= -O2 -Wall -Wextra -fno-strict-aliasing \
	-Wno-null-pointer-arithmetic -Wno-null-pointer-subtraction
CPPFLAGS += -I$(CURDIR)/include -include bsd_compat.h

BUILD := $(CORE7_ROOT)/build/compat
LIB := $(CORE7_ROOT)/build/libbsdcompat.a
SRCS := $(wildcard src/*.c)
OBJS := $(patsubst src/%.c,$(BUILD)/%.o,$(SRCS))

.PHONY: all check clean

all: $(LIB)

$(LIB): $(OBJS)
	$(AR) rcs $@ $(OBJS)

$(BUILD)/%.o: src/%.c
	@mkdir -p $(BUILD)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c $< -o $@

# Warnings inherited from upstream code that we do not want to patch.
$(BUILD)/fts.o: CFLAGS += -Wno-unused-parameter
$(BUILD)/mergesort.o: CFLAGS += -Wno-sign-compare
$(BUILD)/getbsize.o: CFLAGS += -Wno-sign-compare

check: $(LIB)
	$(CC) $(CPPFLAGS) $(CFLAGS) -static tests/compat_test.c $(LIB) -o $(BUILD)/compat_test
	$(BUILD)/compat_test

clean:
	rm -rf $(BUILD) $(LIB)

# Genuinely just opus 5.5 for this


CXX      := clang++
WARN     := -Wall -Wextra -Werror -Wunreachable-code -Wshadow
BASE     := -std=c++20 $(WARN) -Iinclude -MMD -MP -pthread

MODE ?= debug
ifeq ($(MODE),release)
  CXXFLAGS := $(BASE) -O2 -DNDEBUG
  LDFLAGS  := -pthread
else ifeq ($(MODE),debug)
  # AddressSanitizer + UBSan: memory errors and undefined behaviour
  CXXFLAGS := $(BASE) -O2 -g3 -fsanitize=address,undefined -D_GLIBCXX_ASSERTIONS
  LDFLAGS  := -pthread -fsanitize=address,undefined
else ifeq ($(MODE),tsan)
  # ThreadSanitizer: data races. It can't be combined with ASan, so it gets its own mode
  CXXFLAGS := $(BASE) -O1 -g3 -fsanitize=thread -D_GLIBCXX_ASSERTIONS
  LDFLAGS  := -pthread -fsanitize=thread
else
  $(error Unknown MODE '$(MODE)'. Use debug, release or tsan)
endif

ifeq ($(MODE),release)
ifneq ($(filter test,$(MAKECMDGOALS)),)
  $(error Tests rely on assert, which release mode disables. Use MODE=debug)
endif
endif

BUILD_DIR := build/$(MODE)

SRC      := $(wildcard src/*.cpp)
OBJ      := $(SRC:src/%.cpp=$(BUILD_DIR)/obj/%.o)
LIB_OBJ  := $(filter-out $(BUILD_DIR)/obj/main.o,$(OBJ))
APP      := $(BUILD_DIR)/engine

TEST_SRC := $(wildcard tests/*.cpp)
TEST_BIN := $(TEST_SRC:tests/%.cpp=$(BUILD_DIR)/tests/%)

FORMAT_SRC := $(wildcard include/*.hpp src/*.cpp tests/*.cpp)

.PHONY: all run test clean format format-check 

format: 
	clang-format -i $(FORMAT_SRC)
  
format-check:
	clang-format --dry-run --Werror $(FORMAT_SRC)

all: $(APP)

$(APP): $(OBJ)
	@mkdir -p $(@D)
	$(CXX) $^ $(LDFLAGS) -o $@

$(BUILD_DIR)/obj/%.o: src/%.cpp
	@mkdir -p $(@D)
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(BUILD_DIR)/tests/%: tests/%.cpp $(LIB_OBJ)
	@mkdir -p $(@D)
	$(CXX) $(CXXFLAGS) $< $(LIB_OBJ) $(LDFLAGS) -o $@

run: $(APP)
	./$(APP)

test: $(TEST_BIN)
	@for t in $(TEST_BIN); do echo "== $$t"; ./$$t || exit 1; done

clean:
	rm -rf build

-include $(OBJ:.o=.d) $(TEST_BIN:=.d)


# Commands btw
# make to build
# make run to build and run 
# make test builds and runs every test
# make MODE=release builds an optimised version without sanitizers
# make test MODE=tsan builds and runs the tests under ThreadSanitizer (build/tsan)
# make clean wipes it all
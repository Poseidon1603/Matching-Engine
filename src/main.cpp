#include "engine.hpp"
#include "ringbuffer.hpp"
#include <atomic>
#include <cstddef>
#include <cstdio>
#include <span>
#include <thread>

template <typename T> void PrintFill(const Fill<T> &fill) {
  std::printf("trade=%zu order=%zu side=%s price=%d qty=%d remaining=%d "
              "time=%lld\n",
              fill.TradeID, fill.id,
              fill.direction == Side::Buy ? "Buy" : "Sell", fill.price,
              fill.quantity, fill.QuantityRemaining,
              static_cast<long long>(fill.time.count()));
}

template <typename T, std::size_t Capacity>
void Consume(RingBuffer<Fill<T>, Capacity> &Buffer, std::atomic<bool> &done) {
  while (!done.load(std::memory_order_acquire)) {
    if (auto fill = Buffer.pop()) {
      PrintFill(*fill);
    } else {
      std::this_thread::yield();
    }
  }

  // need to make sure the array is empty, but that assumes that done being true
  // means that no more pushes will be done to buffer
  while (!Buffer.empty()) {
    if (auto fill = Buffer.pop()) {
      PrintFill(*fill);
    }
  }
}

int main(void) {
  MatchingEngine<int> Engine;
  RingBuffer<Fill<int>, 64> Buffer;

  std::atomic<bool> done = false;

  std::thread Consumer([&]() { Consume(Buffer, done); });

  Order<int> OrderA = {.price = 100,
                       .quantity = 10,
                       .direction = Side::Buy,
                       .type = Type::Limit};

  // Void casting
  (void)Engine.ExecuteOrder(OrderA);

  // Push in fills to buffer
  std::span<const Fill<int>> rest = Engine.LastFills();

  while (!rest.empty()) {
    rest = Buffer.push_some(rest);
  }

  Order<int> OrderB = {.price = 100,
                       .quantity = 10,
                       .direction = Side::Sell,
                       .type = Type::Limit};

  (void)Engine.ExecuteOrder(OrderB);

  rest = Engine.LastFills();

  while (!rest.empty()) {
    rest = Buffer.push_some(rest);
  }

  done = true;
  if (Consumer.joinable()) {
    Consumer.join();
  }

  return 0;
}
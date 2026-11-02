/// Which state a mock-backed screen should show. Lets loading / empty / error states be seen and tested before real
/// data exists. In debug/profile builds the router reads `?mock=loading|empty|error|data` on /home and
/// /transactions (ignored in release builds).
enum MockScenario {
  data,
  overBudget,
  loading,
  empty,
  error;

  static MockScenario fromQuery(String? value) {
    for (final s in MockScenario.values) {
      if (s.name == value) return s;
    }
    return MockScenario.data;
  }
}

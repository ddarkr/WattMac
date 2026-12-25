func watts(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return measurement(value, unit: " W", decimals: 1)
}

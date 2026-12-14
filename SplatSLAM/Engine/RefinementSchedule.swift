/// Samples the scan in order and separates the views used to compare the two results.
struct RefinementSchedule {
    let training: [Int]
    let evaluation: [Int]

    init(frameCount: Int, maxTraining: Int = 112) {
        guard frameCount > 0 else {
            training = []
            evaluation = []
            return
        }

        let checks = frameCount >= 12 ? min(12, frameCount / 6) : 0
        let heldOut = (0..<checks).map { ($0 + 1) * (frameCount - 1) / (checks + 1) }
        let evaluationSet = Set(heldOut)
        let candidates = (0..<frameCount).filter { !evaluationSet.contains($0) }
        training = Self.evenlySpaced(in: candidates, count: maxTraining)
        evaluation = heldOut.isEmpty ? Self.evenlySpaced(in: candidates, count: 4) : heldOut
    }

    static func evenlySpaced(in values: [Int], count requested: Int) -> [Int] {
        let count = min(requested, values.count)
        guard count > 1 else { return count == 1 ? [values[0]] : [] }
        if count == values.count { return values }
        return (0..<count).map { values[$0 * (values.count - 1) / (count - 1)] }
    }

    struct CropGrid {
        let fullWidth: Int
        let fullHeight: Int
        let width: Int
        let height: Int

        var columns: Int { (fullWidth + width - 1) / width }
        var rows: Int { (fullHeight + height - 1) / height }
        var count: Int { columns * rows }

        func origin(at index: Int) -> SIMD2<Int> {
            let x = columns > 1 ? (index % columns) * (fullWidth - width) / (columns - 1) : 0
            let y = rows > 1 ? (index / columns) * (fullHeight - height) / (rows - 1) : 0
            return SIMD2(x, y)
        }
    }
}

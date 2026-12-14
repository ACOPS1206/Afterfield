for frameCount in [0, 1, 3, 11, 12, 48, 100, 130, 240, 400] {
    let schedule = RefinementSchedule(frameCount: frameCount)
    let training = Set(schedule.training)
    let evaluation = Set(schedule.evaluation)
    precondition(training.count == schedule.training.count)
    precondition(evaluation.count == schedule.evaluation.count)
    precondition(schedule.training.count <= 112)
    precondition(training.union(evaluation).allSatisfy { (0..<frameCount).contains($0) })
    if frameCount > 0 {
        precondition(schedule.training.first == 0 && schedule.training.last == frameCount - 1)
    }
    if frameCount >= 12 {
        precondition(!evaluation.isEmpty && training.isDisjoint(with: evaluation))
    }
}

for (width, height) in [(256, 192), (384, 288), (512, 384), (640, 480), (768, 576), (960, 720)] {
    let grid = RefinementSchedule.CropGrid(fullWidth: 960, fullHeight: 720, width: width, height: height)
    for offset in 0..<grid.count {
        let order = (0..<grid.count).map { ($0 + offset) % grid.count }
        precondition(Set(order).count == grid.count)
    }
    var covered = Set<Int>()
    for i in 0..<grid.count {
        let origin = grid.origin(at: i)
        precondition(origin.x >= 0 && origin.x + width <= grid.fullWidth)
        precondition(origin.y >= 0 && origin.y + height <= grid.fullHeight)
        for y in origin.y..<(origin.y + height) {
            for x in origin.x..<(origin.x + width) {
                covered.insert(y * grid.fullWidth + x)
            }
        }
    }
    precondition(covered.count == grid.fullWidth * grid.fullHeight)
}

print("Refinement schedules keep coverage across the whole scan and image.")

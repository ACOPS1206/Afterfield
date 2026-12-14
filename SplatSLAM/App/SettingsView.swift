import SwiftUI

struct SettingsView: View {
    @ObservedObject var engine: SLAMEngine
    @AppStorage(AppLanguage.preferenceKey) private var language: AppLanguage = .system
    @Environment(\.dismiss) private var dismiss
    @State private var draft = SLAMSettings()
    @State private var loaded = false

    private struct Resolution: Hashable {
        let width: Int
        let height: Int
        var title: String { "\(width)×\(height)" }
    }
    private let resolutions = [Resolution(width: 256, height: 192),
                               Resolution(width: 384, height: 288),
                               Resolution(width: 512, height: 384),
                               Resolution(width: 640, height: 480),
                               Resolution(width: 768, height: 576)]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Language", selection: $language) {
                        Text("System").tag(AppLanguage.system)
                        Text(verbatim: "한국어").tag(AppLanguage.korean)
                        Text(verbatim: "English").tag(AppLanguage.english)
                    }
                }

                Section {
                    Picker("Training resolution", selection: Binding(
                        get: { Resolution(width: draft.trainWidth, height: draft.trainHeight) },
                        set: { draft.trainWidth = $0.width; draft.trainHeight = $0.height })) {
                        ForEach(resolutions, id: \.self) { r in Text(r.title).tag(r) }
                    }
                    Text("Resolution changes take effect after a reset. Max Gaussians: \(draft.capacity). Tile instance limit: \(draft.effectiveMaxTrainInstances). Retained keyframes: \(draft.effectiveMaxKeyframes).")
                        .font(.caption).foregroundStyle(.secondary)
                } header: { Text("Training after reset") }

                Section {
                    LabeledSlider(title: "Maximum iterations/s", value: $draft.maxItersPerSecond, range: 5...240, format: "%.0f")
                    LabeledSlider(title: "GPU budget for training", value: $draft.gpuBudget, range: 0.3...0.9, format: "%.2f")
                    Toggle("Adaptive GPU training budget", isOn: $draft.adaptiveTrainBudget)
                    Stepper("In-flight training buffers: \(draft.liveMaxInflight)", value: $draft.liveMaxInflight, in: 1...3)
                    Toggle("Keep refining after capture", isOn: $draft.refineWhenPaused)
                    Toggle("Randomize the training background", isOn: $draft.randomBackground)
                    Toggle("Focus training on high-error tiles", isOn: $draft.sparseTraining)
                    LabeledSlider(title: "Tile error threshold", value: floatBinding(\.sparseTileError),
                                  range: 0.01...0.1, format: "%.2f")
                    LabeledSlider(title: "Depth loss weight", value: floatBinding(\.depthWeight), range: 0...1, format: "%.2f")
                    LabeledSlider(title: "Earlier keyframe replay share", value: floatBinding(\.kfReplayShare), range: 0...0.8, format: "%.2f")
                    LabeledSlider(title: "Maximum surfel aspect ratio (1 = unlimited)", value: floatBinding(\.maxSurfelAniso), range: 1...10, format: "%.1f")
                    LabeledSlider(title: "TSDF normal alignment threshold ° (0 = off)", value: floatBinding(\.tsdfNormalSnapDeg), range: 0...89, format: "%.0f")
                    LabeledSlider(title: "Position learning rate ×1e-4", value: scaledBinding(\.lrPos, 1e4), range: 0.5...10, format: "%.1f")
                    Stepper("Prune every \(draft.pruneInterval) iterations", value: $draft.pruneInterval, in: 50...1000, step: 50)
                } header: { Text("Optimization") }

                Section {
                    LabeledSlider(title: "Finest voxel size (mm)", value: scaledBinding(\.voxelMin, 1000),
                                  range: 1.0...10, format: "%.1f")
                    LabeledSlider(title: "Voxel-to-pixel footprint ratio", value: floatBinding(\.footprintFactor), range: 1...3, format: "%.1f")
                    Toggle("Larger Gaussians on flat or low-texture surfaces", isOn: $draft.largePlanarGaussians)
                    Stepper("Flat surface coarsening: \(draft.flatPlanarCoarsen)",
                            value: $draft.flatPlanarCoarsen, in: 0...2)
                    LabeledSlider(title: "Color error threshold for new splats", value: floatBinding(\.densifyColorErr), range: 0.05...0.4, format: "%.2f")
                    LabeledSlider(title: "Depth agreement for color seeding (cm, 0 = off)", value: scaledBinding(\.colorSeedDepthTol, 100), range: 0...5, format: "%.1f")
                    Toggle("Cull Gaussians occluded by LiDAR surfaces during training", isOn: $draft.cullOccluded)
                    Toggle("Seed in low-confidence LiDAR regions", isOn: Binding(
                        get: { draft.densifyFallbackConfidence >= 0 },
                        set: { draft.densifyFallbackConfidence = $0 ? 0 : -1 }))
                    LabeledSlider(title: "Fill background beyond LiDAR range (m, 0 = off)", value: floatBinding(\.farFillDepth),
                                  range: 0...8, format: "%.1f")
                    Toggle("Remove floating splats confirmed by multiple views", isOn: $draft.carveFloaters)
                    Toggle("Rebuild surfaces behind removed floaters", isOn: $draft.densifyInfront)
                    Text("Seeding uses finer voxels in textured areas and coarser voxels on flat surfaces. Changes apply to newly added splats.")
                        .font(.caption).foregroundStyle(.secondary)
                } header: { Text("Densification") }

                Section {
                    LabeledSlider(title: "Initial opacity of new Gaussians", value: floatBinding(\.initOpacity), range: 0.1...0.9, format: "%.2f")
                    Toggle("Verify new splats against the last four LiDAR keyframes", isOn: $draft.seedVerify)
                    Toggle("Also verify low-confidence seeds", isOn: $draft.seedVerifyFallback)
                        .disabled(!draft.seedVerify)
                    Toggle("Use fused TSDF depth to remove floaters", isOn: $draft.tsdfCarve)
                    Picker("Fused-depth seeding (experimental)", selection: $draft.fusedSeeding) {
                        Text("Off").tag(0)
                        Text("Fill holes").tag(1)
                        Text("Fill holes and denoise").tag(2)
                    }
                    .disabled(!draft.tsdfCarve)
                    HStack {
                        Button("v4.0 defaults") {
                            draft.voxelMin = 0.006
                            draft.initOpacity = 0.3
                            draft.seedVerify = true
                            draft.seedVerifyFallback = true
                            draft.tsdfCarve = true
                        }
                        Spacer()
                        Button("v3.2 seeding") {
                            draft.voxelMin = 0.0025
                            draft.initOpacity = 0.7
                            draft.seedVerify = false
                            draft.tsdfCarve = false
                        }
                    }
                    .buttonStyle(.bordered)
                } header: { Text("Grain and floating splats") } footer: {
                    Text("The v4.0 preset uses a 6 mm minimum voxel and 0.3 initial opacity. It checks free space in the last four LiDAR keyframes and uses TSDF to remove floating splats. Start a new scan to compare presets.")
                }

                Section {
                    Toggle("High-resolution crop training (\(draft.hrSize.0) px keyframes)", isOn: $draft.hrTraining)
                    LabeledSlider(title: "Crop training share", value: floatBinding(\.hrShare), range: 0...0.9, format: "%.2f")
                        .disabled(!draft.hrTraining)
                    Stepper("Keyframes kept at high resolution: \(draft.hrMaxKeyframes)",
                            value: $draft.hrMaxKeyframes, in: 20...400, step: 20)
                        .disabled(!draft.hrTraining)
                    Toggle("Add detail splats in high-error textured areas", isOn: $draft.detailSeeds)
                        .disabled(!draft.hrTraining)
                    LabeledSlider(title: "Detail seed error threshold", value: floatBinding(\.detailErr), range: 0.03...0.2, format: "%.2f")
                        .disabled(!draft.hrTraining || !draft.detailSeeds)
                    Toggle("Verify detail splat color across views", isOn: Binding(
                        get: { draft.detailVerifyViews > 0 },
                        set: { draft.detailVerifyViews = $0 ? 3 : 0 }))
                        .disabled(!draft.hrTraining || !draft.detailSeeds)
                    Toggle("Constrain detail splats to surfaces", isOn: $draft.detailPlanar)
                        .disabled(!draft.hrTraining || !draft.detailSeeds)
                    Toggle("Reject LiDAR points between depth discontinuities", isOn: Binding(
                        get: { draft.mixedFilterRadius > 0 },
                        set: { draft.mixedFilterRadius = $0 ? 2 : 0 }))
                    Toggle("Align new keyframes before mapping", isOn: $draft.trackBeforeMap)
                    if draft.trackBeforeMap && engine.stats.tbmTried > 0 {
                        Text(AppLanguage.formatted("Aligned %d/%d frames · avg %.1f ms · last %.1f ms · avg correction %.0f mm",
                                    engine.stats.tbmAccepted, engine.stats.tbmTried, engine.stats.tbmMeanMs,
                                    engine.stats.tbmLastMs, engine.stats.tbmMoveMm))
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Toggle("LiDAR loop closure on revisited surfaces", isOn: $draft.loopClosure)
                    if draft.loopClosure && engine.stats.loopTried > 0 {
                        Text(AppLanguage.formatted("Loop closures %d/%d · last %.0f ms · last correction %.0f mm %.1f°",
                                    engine.stats.loopAccepted, engine.stats.loopTried, engine.stats.loopLastMs,
                                    engine.stats.loopLastMm, engine.stats.loopLastDeg))
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Toggle("Refine keyframe poses (6 DoF)", isOn: $draft.poseRefine)
                    LabeledSlider(title: "Maximum position correction (cm, 0 = unlimited)", value: scaledBinding(\.poseMaxT, 100), range: 0...5, format: "%.1f")
                    LabeledSlider(title: "Maximum rotation correction (°)", value: floatBinding(\.poseMaxRDeg), range: 0...3, format: "%.1f")
                    Toggle("Per-keyframe exposure compensation", isOn: $draft.exposureComp)
                    Toggle("Wait for sharper keyframes", isOn: $draft.kfBlurGate)
                    LabeledSlider(title: "Allowed blur in training crops (px)", value: floatBinding(\.kfMaxBlurPx), range: 0.5...5, format: "%.1f")
                        .disabled(!draft.kfBlurGate)
                    LabeledSlider(title: "Maximum locked exposure (ms, 0 = unlimited)", value: floatBinding(\.maxExposureMs),
                                  range: 0...33, format: "%.0f")
                    HStack {
                        Button("v5.1 defaults") {
                            draft.hrTraining = true
                            draft.hrShare = 0.5
                            draft.detailSeeds = true
                            draft.detailErr = 0.08
                            draft.detailVerifyViews = 3
                            draft.detailPlanar = true
                            draft.poseRefine = true
                            draft.exposureComp = false
                            draft.kfBlurGate = true
                            draft.kfMaxBlurPx = 1.5
                            draft.maxExposureMs = 10
                            draft.mixedFilterRadius = 2
                            draft.densifyFallbackEdge = 0.05
                            draft.displayScale = max(draft.displayScale, 0.6)
                        }
                        Spacer()
                        Button("Compare with v4.0") {
                            draft.hrTraining = false
                            draft.detailSeeds = false
                            draft.poseRefine = false
                            draft.exposureComp = false
                            draft.kfBlurGate = false
                            draft.maxExposureMs = 0
                            draft.mixedFilterRadius = 0
                            draft.densifyFallbackEdge = 0
                        }
                    }
                    .buttonStyle(.bordered)
                } header: { Text("High-resolution crops and detail splats") } footer: {
                    Text("Crops train texture from the original camera frames. Keyframe poses can also be refined. Detail seeding is off by default.")
                }

                Section {
                    LabeledSlider(title: "2DGS ray-plane depth distortion weight (0 = off)", value: floatBinding(\.distWeight),
                                  range: 0...0.5, format: "%.2f")
                    Toggle("Normalize depth loss by coverage", isOn: $draft.normDepthLoss)
                    Button("2DGS defaults") {
                        draft.distWeight = 0.15
                        draft.normDepthLoss = true
                        draft.detailSeeds = false
                        draft.hrTraining = true
                        draft.poseRefine = true
                        draft.voxelMin = 0.006
                        draft.densifyScaleFactor = 0.75
                        draft.initOpacity = 0.4
                    }
                    .buttonStyle(.bordered)
                } header: { Text("2DGS ray-plane intersection") } footer: {
                    Text("2DGS renders splats using ray-plane intersections. Recent versions use the memory previously used by local 4×4 textures to support more splats.")
                }

                Section {
                    Stepper("LiDAR sampling stride: \(Int(draft.densifyStride))", value: uintBinding(\.densifyStride), in: 1...4)
                    Picker("Depth confidence", selection: uintBinding(\.minConfidence)) {
                        Text("Low").tag(0)
                        Text("Medium").tag(1)
                        Text("High").tag(2)
                    }
                    Toggle("Use smoothed depth", isOn: $draft.useSmoothedDepth)
                    LabeledSlider(title: "Maximum depth (m)", value: floatBinding(\.maxDepth), range: 1...5, format: "%.1f")
                    LabeledSlider(title: "Keyframe translation threshold (cm)", value: scaledBinding(\.kfMinTranslation, 100), range: 2...30, format: "%.0f")
                    Toggle("Lock exposure and white balance while scanning", isOn: $draft.lockExposure)
                } header: { Text("LiDAR and keyframes") }

                Section {
                    LabeledSlider(title: "Render scale", value: floatBinding(\.displayScale), range: 0.25...1, format: "%.2f")
                    LabeledSlider(title: "Overlay opacity", value: floatBinding(\.blend), range: 0...1, format: "%.2f")
                    LabeledSlider(title: "Maximum depth shading range (m)", value: floatBinding(\.depthRangeMax), range: 1...8, format: "%.1f")
                    Toggle("Reuse sorting when the camera hardly moves", isOn: $draft.displaySortReuse)
                    Toggle("Cull chunks outside the view frustum", isOn: $draft.displayChunkCull)
                    LabeledSlider(title: "Grazing-angle fade threshold (0 = off)", value: floatBinding(\.displayGrazingCos), range: 0...0.2, format: "%.2f")
                    LabeledSlider(title: "Live and driving grazing-angle fade (0 = off)", value: floatBinding(\.liveGrazingCos), range: 0...0.1, format: "%.3f")
                    Toggle("Face new splats with no normal toward the camera", isOn: $draft.seedFaceCamera)
                } header: { Text("Display") }

                Section {
                    Toggle("Animate newly added splats", isOn: $draft.birthAnimation)
                    Toggle("Reality-to-Gaussian portal (press and hold)", isOn: $draft.portalReveal)
                    Picker("Portal shape", selection: $draft.portalStyle) {
                        ForEach(PortalStyle.allCases) { Text(LocalizedStringKey($0.title)).tag($0.rawValue) }
                    }
                    .disabled(!draft.portalReveal)
                    Toggle("Draw a circle to open a jungle portal", isOn: $draft.jungleRift)
                } header: { Text("Effects") } footer: {
                    Text("The animation highlights newly added splats. Press and hold to open the portal. It also opens once when you switch to the Gaussian view.")
                }

                Section {
                    Toggle("Record keyframe images, LiDAR depth, and ARKit poses", isOn: $draft.recordDataset)
                    Button {
                        engine.exportDataset()
                    } label: {
                        HStack {
                            Text("Export dataset (COLMAP, depth, and map)")
                            Spacer()
                            if engine.isExportingDataset { ProgressView() }
                        }
                    }
                    .disabled(engine.stats.keyframes == 0 || engine.isExportingDataset)
                    if let err = engine.datasetError {
                        Text(LocalizedStringKey(err)).font(.caption).foregroundStyle(.red)
                    }
                } header: { Text("Offline dataset") } footer: {
                    Text("The ZIP includes keyframe JPEGs, LiDAR depth and confidence, ARKit poses, a COLMAP model, and the current PLY map. Use the COLMAP data for offline training or replay the scan with Tools/sim.")
                }

                Section {
                    Text(LocalizedStringKey(engine.stats.selfTest))
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(engine.stats.selfTestPassed ? Color.green : Color.red)
                    Button {
                        engine.profile()
                    } label: {
                        HStack {
                            Text("Profile GPU time for a training iteration")
                            Spacer()
                            if engine.isProfiling { ProgressView() }
                        }
                    }
                    .disabled(engine.stats.gaussians == 0 || engine.isProfiling || engine.hasRefinedScene)
                    if !engine.profileText.isEmpty {
                        Text(engine.profileText)
                            .font(.system(size: 12, design: .monospaced))
                            .textSelection(.enabled)
                    }
                } header: { Text("Diagnostics") } footer: {
                    Text("GPU diagnostics check scanning, sorting, rendering, and training. If a check fails, share its result and the profile.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        engine.apply(settings: draft)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            if !loaded {
                draft = engine.currentSettings
                loaded = true
            }
        }
        .onChange(of: language) { _, _ in engine.profileText = "" }
        .onDisappear { engine.datasetItem = nil }
        .sheet(item: $engine.datasetItem) { item in
            ActivityView(items: [item.url])
        }
    }

    private func floatBinding(_ kp: WritableKeyPath<SLAMSettings, Float>) -> Binding<Double> {
        Binding(get: { Double(draft[keyPath: kp]) }, set: { draft[keyPath: kp] = Float($0) })
    }

    private func scaledBinding(_ kp: WritableKeyPath<SLAMSettings, Float>, _ scale: Double) -> Binding<Double> {
        Binding(get: { Double(draft[keyPath: kp]) * scale }, set: { draft[keyPath: kp] = Float($0 / scale) })
    }

    private func uintBinding(_ kp: WritableKeyPath<SLAMSettings, UInt32>) -> Binding<Int> {
        Binding(get: { Int(draft[keyPath: kp]) }, set: { draft[keyPath: kp] = UInt32(max(0, $0)) })
    }
}

private struct LabeledSlider: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: format, value)).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range)
        }
    }
}

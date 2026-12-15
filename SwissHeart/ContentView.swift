import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var vm = SwissHeartViewModel()

    @State private var showTargetFilePicker = false
    @State private var showDeviceImagePicker = false
    @State private var showDeviceEditorSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Заголовок SwissHeart без Telegram
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SwissHeart")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                        Text("SideStore • Standalone")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 8)

                    // Карточка устройства + смена модели, картинки, цвета и языка
                    deviceCard

                    // Переключатель между 2 эксплоитами (Escape / hotd0g)
                    exploitSelectorCard

                    // Выбор режима и мгновенный запуск при выборе файла
                    modeAndInstantRunCard

                    // Состояние активного эксплоита
                    statusCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(Color.black.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .fileImporter(
                isPresented: $showTargetFilePicker,
                allowedContentTypes: vm.selectedTarget == .animatedWallpaper ? [.gif, .image] : [.item],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let first = urls.first {
                    vm.pickAndRunImmediately(url: first)
                }
            }
            .fileImporter(
                isPresented: $showDeviceImagePicker,
                allowedContentTypes: [.image],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let first = urls.first {
                    vm.saveCustomDeviceImage(from: first)
                }
            }
            .sheet(isPresented: $showDeviceEditorSheet) {
                DeviceCustomizerSheet(vm: vm)
            }
        }
    }

    private var deviceCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                deviceThumbnail
                    .frame(width: 74, height: 112)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 5) {
                    Text(vm.effectiveModelTitle)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    Text(vm.devicePreset.iosLabel)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(vm.effectiveColorTitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text(vm.selectedExploit.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.22))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                        .padding(.top, 2)
                }

                Spacer()
            }

            Divider().overlay(Color.white.opacity(0.1))

            Button {
                showDeviceEditorSheet = true
            } label: {
                HStack {
                    Text("Сменить модель и цвет")
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Divider().overlay(Color.white.opacity(0.1))

            Button {
                showDeviceImagePicker = true
            } label: {
                HStack {
                    Text("Сменить картинку устройства")
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }

            Divider().overlay(Color.white.opacity(0.1))

            Button {
                vm.cycleLanguage()
            } label: {
                HStack {
                    Text("Сменить язык (\(vm.language.rawValue))")
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder
    private var deviceThumbnail: some View {
        if let url = vm.customDeviceImageURL,
           let uiImg = UIImage(contentsOfFile: url.path) {
            Image(uiImage: uiImg)
                .resizable()
                .scaledToFill()
        } else {
            Image(systemName: vm.devicePreset.symbolName)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.white.opacity(0.85))
        }
    }

    private var exploitSelectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Движок эксплоита", systemImage: "cpu")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Picker("Движок эксплоита", selection: Binding(
                get: { vm.selectedExploit },
                set: { vm.switchExploit(to: $0) }
            )) {
                ForEach(ExploitEngineType.allCases) { engine in
                    Text(engine.rawValue).tag(engine)
                }
            }
            .pickerStyle(.segmented)

            Text(vm.selectedExploit.badgeText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var modeAndInstantRunCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Режим", selection: Binding(
                get: { vm.selectedTarget },
                set: { vm.switchTarget(to: $0) }
            )) {
                Text("Анимированные обои").tag(ModTarget.animatedWallpaper)
                if vm.selectedExploit == .hotd0g {
                    Text("Тема экрана пароля").tag(ModTarget.passcodeTheme)
                }
            }
            .pickerStyle(.segmented)

            Button {
                showTargetFilePicker = true
            } label: {
                HStack {
                    if vm.isBusy {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(
                        vm.selectedTarget == .animatedWallpaper
                        ? "Выбрать анимированные обои"
                        : "Выбрать тему пароля"
                    )
                    .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(vm.isBusy)

            if let lastFile = vm.lastAppliedFileName {
                Text("Последний файл: \(lastFile)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Состояние \(vm.selectedExploit.rawValue)", systemImage: "checkmark.shield")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title2)
                    .foregroundStyle(.green)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Эксплоит активен")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                    Text(vm.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct DeviceCustomizerSheet: View {
    @ObservedObject var vm: SwissHeartViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Модели") {
                    ForEach(DevicePreset.presets) { preset in
                        Button {
                            vm.selectPreset(preset)
                        } label: {
                            HStack {
                                Image(systemName: preset.symbolName)
                                Text(preset.modelName)
                                Spacer()
                                if vm.devicePreset.id == preset.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                Section("Своё название и цвет") {
                    TextField("Модель (например, iPhone Duo)", text: $vm.customModelName)
                    TextField("Цвет", text: $vm.customColorName)
                }
            }
            .navigationTitle("Модель и цвет")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

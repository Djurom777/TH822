//
//  ContentView.swift
//  MediGlow - Professional Medication Tracking App
//
//  Created by IGOR on 29/09/2025.
//

import SwiftUI

// MARK: - Data Models
struct Medication: Identifiable, Codable {
    var id = UUID()
    var name: String
    var dosage: String
    var time: Date
    var isTaken: Bool = false
    var dateAdded: Date = Date()
    var isTemplate: Bool = false // Template for recurring medications
    var weekdays: Set<Int> = [] // Days of week (1-7, where 1 = Sunday)
    var templateId: UUID? = nil // Template ID for daily records
    var dateFor: Date? = nil // Specific date for daily record
}

struct Doctor: Identifiable, Codable {
    var id = UUID()
    var name: String
    var specialty: String
    var phone: String
    var email: String
    var clinic: String
    var officeNumber: String
    var notes: String
    var dateAdded: Date = Date()
}

// Расширение для работы с днями недели
extension Medication {
    var weekdayNames: [String] {
        let calendar = Calendar.current
        let weekdaySymbols = calendar.shortWeekdaySymbols
        return weekdays.sorted().compactMap { dayIndex in
            guard dayIndex >= 1 && dayIndex <= 7 else { return nil }
            return weekdaySymbols[dayIndex - 1]
        }
    }
    
    func shouldShowToday() -> Bool {
        guard isTemplate else { return true }
        let today = Calendar.current.component(.weekday, from: Date())
        return weekdays.contains(today)
    }
}

// MARK: - App State Management
class MedicationStore: ObservableObject {
    @Published var medications: [Medication] = []
    @Published var doctors: [Doctor] = []
    @Published var hasCompletedOnboarding: Bool = false
    @Published var streakDays: Int = 0
    @Published var totalMedications: Int = 0
    @Published var completedMedications: Int = 0
    
    init() {
        loadData()
        addSampleData()
        generateDailyMedications()
    }
    
    private func addSampleData() {
        if medications.isEmpty {
            let calendar = Calendar.current
            let now = Date()
            
            // Create medication templates with schedules
            medications = [
                Medication(
                    name: "Aspirin",
                    dosage: "100mg",
                    time: calendar.date(bySettingHour: 9, minute: 0, second: 0, of: now) ?? now,
                    isTemplate: true,
                    weekdays: [2, 4, 6] // Monday, Wednesday, Friday
                ),
                Medication(
                    name: "Vitamin D",
                    dosage: "1000 IU",
                    time: calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now) ?? now,
                    isTemplate: true,
                    weekdays: [1, 2, 3, 4, 5, 6, 7] // Every day
                ),
                Medication(
                    name: "Omega-3",
                    dosage: "500mg",
                    time: calendar.date(bySettingHour: 18, minute: 30, second: 0, of: now) ?? now,
                    isTemplate: true,
                    weekdays: [2, 3, 4, 5, 6] // Weekdays
                )
            ]
            saveData()
            generateDailyMedications()
            updateStatistics()
        }
        
        // Add sample doctors if none exist
        if doctors.isEmpty {
            doctors = [
                Doctor(
                    name: "Dr. Sarah Johnson",
                    specialty: "Cardiologist",
                    phone: "+1 (555) 123-4567",
                    email: "s.johnson@heartclinic.com",
                    clinic: "Heart Health Center",
                    officeNumber: "Room 205",
                    notes: "Specializes in preventive cardiology"
                ),
                Doctor(
                    name: "Dr. Michael Chen",
                    specialty: "General Practitioner",
                    phone: "+1 (555) 987-6543",
                    email: "m.chen@familycare.com",
                    clinic: "Family Care Medical Center",
                    officeNumber: "Room 101",
                    notes: "Primary care physician"
                )
            ]
            saveData()
        }
    }
    
    // Генерация ежедневных записей на основе шаблонов
    func generateDailyMedications() {
        let calendar = Calendar.current
        let today = Date()
        let todayWeekday = calendar.component(.weekday, from: today)
        
        // Удаляем старые ежедневные записи (старше вчерашнего дня)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        medications.removeAll { medication in
            if let dateFor = medication.dateFor {
                return dateFor < calendar.startOfDay(for: yesterday)
            }
            return false
        }
        
        // Создаем записи на сегодня для подходящих шаблонов
        let templates = medications.filter { $0.isTemplate }
        let todayStart = calendar.startOfDay(for: today)
        
        for template in templates {
            if template.weekdays.contains(todayWeekday) {
                // Проверяем, есть ли уже запись на сегодня для этого шаблона
                let existsToday = medications.contains { medication in
                    medication.templateId == template.id &&
                    medication.dateFor != nil &&
                    calendar.isDate(medication.dateFor!, inSameDayAs: today)
                }
                
                if !existsToday {
                    // Создаем новую запись на сегодня
                    var dailyMedication = template
                    dailyMedication.id = UUID()
                    dailyMedication.isTemplate = false
                    dailyMedication.templateId = template.id
                    dailyMedication.dateFor = todayStart
                    dailyMedication.isTaken = false
                    
                    // Устанавливаем время на сегодня
                    let timeComponents = calendar.dateComponents([.hour, .minute], from: template.time)
                    dailyMedication.time = calendar.date(bySettingHour: timeComponents.hour ?? 0, 
                                                       minute: timeComponents.minute ?? 0, 
                                                       second: 0, of: today) ?? today
                    
                    medications.append(dailyMedication)
                }
            }
        }
        
        saveData()
    }
    
    func addMedication(_ medication: Medication) {
        medications.append(medication)
        if medication.isTemplate {
            generateDailyMedications()
        }
        saveData()
        updateStatistics()
    }
    
    func updateMedication(_ medication: Medication) {
        if let index = medications.firstIndex(where: { $0.id == medication.id }) {
            medications[index] = medication
            if medication.isTemplate {
                generateDailyMedications()
            }
            saveData()
            updateStatistics()
        }
    }
    
    func deleteMedication(_ medication: Medication) {
        if medication.isTemplate {
            // Удаляем шаблон и все связанные ежедневные записи
            medications.removeAll { $0.id == medication.id || $0.templateId == medication.id }
        } else {
            medications.removeAll { $0.id == medication.id }
        }
        saveData()
        updateStatistics()
    }
    
    func toggleMedicationStatus(_ medication: Medication) {
        if let index = medications.firstIndex(where: { $0.id == medication.id }) {
            medications[index].isTaken.toggle()
            saveData()
            updateStatistics()
        }
    }
    
    func resetProgress() {
        medications.removeAll()
        streakDays = 0
        totalMedications = 0
        completedMedications = 0
        saveData()
    }
    
    // MARK: - Doctor Management
    func addDoctor(_ doctor: Doctor) {
        doctors.append(doctor)
        saveData()
    }
    
    func updateDoctor(_ doctor: Doctor) {
        if let index = doctors.firstIndex(where: { $0.id == doctor.id }) {
            doctors[index] = doctor
            saveData()
        }
    }
    
    func deleteDoctor(_ doctor: Doctor) {
        doctors.removeAll { $0.id == doctor.id }
        saveData()
    }
    
    private func updateStatistics() {
        // Считаем только ежедневные записи (не шаблоны)
        let dailyMedications = medications.filter { !$0.isTemplate }
        let todayMedications = dailyMedications.filter { medication in
            guard let dateFor = medication.dateFor else { return false }
            return Calendar.current.isDate(dateFor, inSameDayAs: Date())
        }
        
        totalMedications = todayMedications.count
        completedMedications = todayMedications.filter { $0.isTaken }.count
        
        // Simple streak calculation - days with all medications taken
        let takenToday = todayMedications.allSatisfy { $0.isTaken }
        if takenToday && totalMedications > 0 {
            streakDays += 1
        }
    }
    
    var completionPercentage: Double {
        guard totalMedications > 0 else { return 0 }
        return Double(completedMedications) / Double(totalMedications) * 100
    }
    
    // Получить лекарства на сегодня
    var todayMedications: [Medication] {
        let today = Date()
        return medications.filter { medication in
            if medication.isTemplate { return false }
            guard let dateFor = medication.dateFor else { return false }
            return Calendar.current.isDate(dateFor, inSameDayAs: today)
        }.sorted { $0.time < $1.time }
    }
    
    // Получить шаблоны лекарств
    var medicationTemplates: [Medication] {
        return medications.filter { $0.isTemplate }.sorted { $0.name < $1.name }
    }
    
    private func saveData() {
        if let encoded = try? JSONEncoder().encode(medications) {
            UserDefaults.standard.set(encoded, forKey: "medications")
        }
        if let encoded = try? JSONEncoder().encode(doctors) {
            UserDefaults.standard.set(encoded, forKey: "doctors")
        }
        UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding")
        UserDefaults.standard.set(streakDays, forKey: "streakDays")
    }
    
    private func loadData() {
        if let data = UserDefaults.standard.data(forKey: "medications"),
           let decoded = try? JSONDecoder().decode([Medication].self, from: data) {
            medications = decoded
        }
        if let data = UserDefaults.standard.data(forKey: "doctors"),
           let decoded = try? JSONDecoder().decode([Doctor].self, from: data) {
            doctors = decoded
        }
        hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        streakDays = UserDefaults.standard.integer(forKey: "streakDays")
        updateStatistics()
    }
}

// MARK: - Color Theme
extension Color {
    static let mediGlowDark = Color(hex: "0e0e0e")
    static let mediGlowSecondary = Color(hex: "1a1c1e")
    static let mediGlowPrimary = Color(hex: "28a809")
    static let mediGlowAccent = Color(hex: "e6053a")
    static let mediGlowHighlight = Color(hex: "d17305")
    
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Onboarding Screen
struct OnboardingView: View {
    @ObservedObject var store: MedicationStore
    @State private var currentPage = 0
    @State private var showContent = false
    
    var body: some View {
        ZStack {
            Color.mediGlowDark.ignoresSafeArea()
            
            TabView(selection: $currentPage) {
                OnboardingPage(
                    icon: "pills.fill",
                    title: "Track Your Health",
                    subtitle: "Never miss a medication with smart reminders and easy tracking",
                    showContent: $showContent
                )
                .tag(0)
                
                OnboardingPage(
                    icon: "clock.fill",
                    title: "Perfect Timing",
                    subtitle: "Set custom schedules and get notified at the right moment",
                    showContent: $showContent
                )
                .tag(1)
                
                OnboardingPage(
                    icon: "chart.line.uptrend.xyaxis",
                    title: "Monitor Progress",
                    subtitle: "View your streaks and stay motivated with detailed statistics",
                    showContent: $showContent
                )
                .tag(2)
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
            .indexViewStyle(PageIndexViewStyle(backgroundDisplayMode: .always))
            .gesture(DragGesture().onEnded { _ in }) // Disable swipe gesture
            
            VStack {
                Spacer()
                
                // Navigation buttons
                HStack(spacing: 20) {
                    // Skip button (always visible)
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.5)) {
                            store.hasCompletedOnboarding = true
                        }
                    }) {
                        Text("Skip")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    
                    Spacer()
                    
                    // Previous button (visible from page 1)
                    if currentPage > 0 {
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                currentPage -= 1
                            }
                        }) {
                            HStack {
                                Image(systemName: "chevron.left")
                                Text("Previous")
                            }
                            .font(.subheadline)
                            .foregroundColor(.mediGlowHighlight)
                        }
                        .transition(.opacity)
                    }
                    
                    // Next/Start button
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            if currentPage < 2 {
                                currentPage += 1
                            } else {
                                store.hasCompletedOnboarding = true
                            }
                        }
                    }) {
                        HStack {
                            Text(currentPage == 2 ? "Start Tracking" : "Next")
                                .font(currentPage == 2 ? .headline : .subheadline)
                            if currentPage < 2 {
                                Image(systemName: "chevron.right")
                            } else {
                                Image(systemName: "arrow.right")
                            }
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, currentPage == 2 ? 24 : 16)
                        .padding(.vertical, currentPage == 2 ? 12 : 8)
                        .background(
                            currentPage == 2 ? 
                            LinearGradient(
                                colors: [Color.mediGlowPrimary, Color.mediGlowPrimary.opacity(0.8)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ) : 
                            LinearGradient(
                                colors: [Color.mediGlowHighlight, Color.mediGlowHighlight.opacity(0.8)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(currentPage == 2 ? 12 : 8)
                        .shadow(
                            color: (currentPage == 2 ? Color.mediGlowPrimary : Color.mediGlowHighlight).opacity(0.3), 
                            radius: currentPage == 2 ? 10 : 5, 
                            x: 0, 
                            y: currentPage == 2 ? 5 : 3
                        )
                    }
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 50)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).delay(0.2)) {
                showContent = true
            }
        }
    }
}

struct OnboardingPage: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var showContent: Bool
    
    var body: some View {
        VStack(spacing: 40) {
            Spacer()
            
            Image(systemName: icon)
                .font(.system(size: 80))
                .foregroundColor(.mediGlowPrimary)
                .scaleEffect(showContent ? 1.0 : 0.5)
                .opacity(showContent ? 1.0 : 0.0)
                .animation(.spring(response: 0.8, dampingFraction: 0.6).delay(0.3), value: showContent)
            
            VStack(spacing: 16) {
                Text(title)
                    .font(.largeTitle)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .opacity(showContent ? 1.0 : 0.0)
                    .offset(y: showContent ? 0 : 30)
                    .animation(.easeOut(duration: 0.6).delay(0.5), value: showContent)
                
                Text(subtitle)
                    .font(.body)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                    .opacity(showContent ? 1.0 : 0.0)
                    .offset(y: showContent ? 0 : 30)
                    .animation(.easeOut(duration: 0.6).delay(0.7), value: showContent)
            }
            
            Spacer()
        }
    }
}

// MARK: - Main Medications Screen
struct MedicationsListView: View {
    @ObservedObject var store: MedicationStore
    @State private var showingAddMedication = false
    @State private var selectedMedication: Medication?
    
    var body: some View {
        ZStack {
            Color.mediGlowDark.ignoresSafeArea()
            
            ScrollView {
                LazyVStack(spacing: 16) {
                    // Header Stats
                    HStack(spacing: 20) {
                        StatCard(
                            title: "Today",
                            value: "\(store.completedMedications)/\(store.totalMedications)",
                            color: .mediGlowPrimary
                        )
                        
                        StatCard(
                            title: "Streak",
                            value: "\(store.streakDays) days",
                            color: .mediGlowHighlight
                        )
                    }
                    .padding(.horizontal)
                    .padding(.top)
                    
                    // Today's Medications List
                    ForEach(store.todayMedications) { medication in
                        MedicationCard(
                            medication: medication,
                            onToggle: { store.toggleMedicationStatus(medication) },
                            onEdit: { selectedMedication = medication },
                            onDelete: { store.deleteMedication(medication) }
                        )
                        .padding(.horizontal)
                    }
                    
                    if store.todayMedications.isEmpty {
                        EmptyStateView()
                            .padding(.top, 50)
                    }
                    
                    Spacer(minLength: 100)
                }
            }
            
            // Floating Add Button
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button(action: { showingAddMedication = true }) {
                        Image(systemName: "plus")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(Color.mediGlowPrimary)
                            .clipShape(Circle())
                            .shadow(color: Color.mediGlowPrimary.opacity(0.3), radius: 10, x: 0, y: 5)
                    }
                    .padding(.trailing, 20)
                    .padding(.bottom, 20)
                }
            }
        }
        .navigationTitle("Today's Medications")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                NavigationLink(destination: MedicationTemplatesView(store: store)) {
                    Image(systemName: "calendar")
                        .foregroundColor(.mediGlowPrimary)
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: SettingsView(store: store)) {
                    Image(systemName: "gearshape.fill")
                        .foregroundColor(.mediGlowPrimary)
                }
            }
        }
        .sheet(isPresented: $showingAddMedication) {
            AddEditMedicationView(store: store, medication: nil)
        }
        .sheet(item: $selectedMedication) { medication in
            AddEditMedicationView(store: store, medication: medication)
        }
        .onAppear {
            store.generateDailyMedications()
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundColor(.gray)
            Text(value)
                .font(.title2)
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.mediGlowSecondary)
        .cornerRadius(12)
    }
}

struct MedicationCard: View {
    let medication: Medication
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Status Button
            Button(action: onToggle) {
                Image(systemName: medication.isTaken ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(medication.isTaken ? .mediGlowPrimary : .gray)
            }
            
            // Medication Info
            VStack(alignment: .leading, spacing: 4) {
                Text(medication.name)
                    .font(.headline)
                    .foregroundColor(.white)
                
                Text(medication.dosage)
                    .font(.subheadline)
                    .foregroundColor(.gray)
                
                Text(medication.time, style: .time)
                    .font(.caption)
                    .foregroundColor(.mediGlowHighlight)
            }
            
            Spacer()
            
            // Action Buttons
            HStack(spacing: 12) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundColor(.mediGlowHighlight)
                        .frame(width: 32, height: 32)
                        .background(Color.mediGlowSecondary)
                        .clipShape(Circle())
                }
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundColor(.mediGlowAccent)
                        .frame(width: 32, height: 32)
                        .background(Color.mediGlowSecondary)
                        .clipShape(Circle())
                }
            }
        }
        .padding()
        .background(Color.mediGlowSecondary)
        .cornerRadius(16)
        .opacity(medication.isTaken ? 0.7 : 1.0)
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "pills")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No medications today")
                .font(.title2)
                .foregroundColor(.white)
            
            Text("Create a schedule or add medications for today")
                .font(.body)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

// MARK: - Add/Edit Medication Screen
struct AddEditMedicationView: View {
    @ObservedObject var store: MedicationStore
    let medication: Medication?
    
    @State private var name: String = ""
    @State private var dosage: String = ""
    @State private var time: Date = Date()
    @State private var isTemplate: Bool = false
    @State private var selectedWeekdays: Set<Int> = []
    @Environment(\.presentationMode) var presentationMode
    
    var isEditing: Bool { medication != nil }
    
    private let weekdays = [
        (1, "Sun"), (2, "Mon"), (3, "Tue"), (4, "Wed"), 
        (5, "Thu"), (6, "Fri"), (7, "Sat")
    ]
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.mediGlowDark.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        // Form Fields
                        VStack(spacing: 20) {
                            CustomTextField(
                                title: "Medicine Name",
                                text: $name,
                                placeholder: "e.g., Aspirin"
                            )
                            
                            CustomTextField(
                                title: "Dosage",
                                text: $dosage,
                                placeholder: "e.g., 100mg"
                            )
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Time")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                
                                DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                                    .datePickerStyle(WheelDatePickerStyle())
                                    .labelsHidden()
                                    .colorScheme(.dark)
                            }
                            
                            // Schedule toggle
                            VStack(alignment: .leading, spacing: 12) {
                                Toggle("Create medication schedule", isOn: $isTemplate)
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .toggleStyle(SwitchToggleStyle(tint: .mediGlowPrimary))
                                
                                if isTemplate {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Days of week")
                                            .font(.subheadline)
                                            .foregroundColor(.gray)
                                        
                                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                                            ForEach(weekdays, id: \.0) { dayNumber, dayName in
                                                Button(action: {
                                                    if selectedWeekdays.contains(dayNumber) {
                                                        selectedWeekdays.remove(dayNumber)
                                                    } else {
                                                        selectedWeekdays.insert(dayNumber)
                                                    }
                                                }) {
                                                    Text(dayName)
                                                        .font(.caption)
                                                        .foregroundColor(selectedWeekdays.contains(dayNumber) ? .white : .gray)
                                                        .frame(width: 32, height: 32)
                                                        .background(
                                                            selectedWeekdays.contains(dayNumber) 
                                                            ? Color.mediGlowPrimary 
                                                            : Color.mediGlowSecondary
                                                        )
                                                        .clipShape(Circle())
                                                }
                                            }
                                        }
                                    }
                                    .padding(.top, 8)
                                }
                            }
                            .padding()
                            .background(Color.mediGlowSecondary)
                            .cornerRadius(12)
                        }
                        .padding()
                        
                        Spacer(minLength: 50)
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Medication" : "Add Medication")
            .navigationBarTitleDisplayMode(.inline)
            .preferredColorScheme(.dark)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                    .foregroundColor(.mediGlowAccent)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveMedication()
                    }
                    .foregroundColor(.mediGlowPrimary)
                    .disabled(name.isEmpty || dosage.isEmpty || (isTemplate && selectedWeekdays.isEmpty))
                }
            }
        }
        .onAppear {
            if let medication = medication {
                name = medication.name
                dosage = medication.dosage
                time = medication.time
                isTemplate = medication.isTemplate
                selectedWeekdays = medication.weekdays
            }
        }
    }
    
    private func saveMedication() {
        if let existingMedication = medication {
            var updatedMedication = existingMedication
            updatedMedication.name = name
            updatedMedication.dosage = dosage
            updatedMedication.time = time
            updatedMedication.isTemplate = isTemplate
            updatedMedication.weekdays = isTemplate ? selectedWeekdays : []
            store.updateMedication(updatedMedication)
        } else {
            let newMedication = Medication(
                name: name, 
                dosage: dosage, 
                time: time,
                isTemplate: isTemplate,
                weekdays: isTemplate ? selectedWeekdays : []
            )
            store.addMedication(newMedication)
        }
        
        presentationMode.wrappedValue.dismiss()
    }
}

struct CustomTextField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundColor(.white)
            
            TextField(placeholder, text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .padding()
                .background(Color.mediGlowSecondary)
                .cornerRadius(12)
                .foregroundColor(.white)
        }
    }
}

// MARK: - Medication Templates Screen
struct MedicationTemplatesView: View {
    @ObservedObject var store: MedicationStore
    @State private var showingAddTemplate = false
    @State private var selectedTemplate: Medication?
    
    var body: some View {
        ZStack {
            Color.mediGlowDark.ignoresSafeArea()
            
            ScrollView {
                LazyVStack(spacing: 16) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Medication Schedules")
                            .font(.title2)
                            .foregroundColor(.white)
                        Text("Create schedules to automatically add medications on specific days")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.top)
                    
                    // Templates List
                    ForEach(store.medicationTemplates) { template in
                        MedicationTemplateCard(
                            template: template,
                            onEdit: { selectedTemplate = template },
                            onDelete: { store.deleteMedication(template) }
                        )
                        .padding(.horizontal)
                    }
                    
                    if store.medicationTemplates.isEmpty {
                        VStack(spacing: 20) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 60))
                                .foregroundColor(.gray)
                            
                            Text("No schedules")
                                .font(.title2)
                                .foregroundColor(.white)
                            
                            Text("Create a schedule to automatically add medications")
                                .font(.body)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                        }
                        .padding()
                        .padding(.top, 50)
                    }
                    
                    Spacer(minLength: 100)
                }
            }
            
            // Floating Add Button
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button(action: { showingAddTemplate = true }) {
                        Image(systemName: "plus")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(Color.mediGlowPrimary)
                            .clipShape(Circle())
                            .shadow(color: Color.mediGlowPrimary.opacity(0.3), radius: 10, x: 0, y: 5)
                    }
                    .padding(.trailing, 20)
                    .padding(.bottom, 20)
                }
            }
        }
        .navigationTitle("Schedules")
        .navigationBarTitleDisplayMode(.large)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingAddTemplate) {
            AddEditMedicationView(store: store, medication: nil)
        }
        .sheet(item: $selectedTemplate) { template in
            AddEditMedicationView(store: store, medication: template)
        }
        .onAppear {
            store.generateDailyMedications()
        }
    }
}

struct MedicationTemplateCard: View {
    let template: Medication
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(template.name)
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Text(template.dosage)
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    
                    Text(template.time, style: .time)
                        .font(.caption)
                        .foregroundColor(.mediGlowHighlight)
                }
                
                Spacer()
                
                // Action Buttons
                HStack(spacing: 12) {
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundColor(.mediGlowHighlight)
                            .frame(width: 32, height: 32)
                            .background(Color.mediGlowSecondary)
                            .clipShape(Circle())
                    }
                    
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundColor(.mediGlowAccent)
                            .frame(width: 32, height: 32)
                            .background(Color.mediGlowSecondary)
                            .clipShape(Circle())
                    }
                }
            }
            
            // Weekdays display
            if !template.weekdays.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Days:")
                        .font(.caption)
                        .foregroundColor(.gray)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                        ForEach(template.weekdayNames, id: \.self) { dayName in
                            Text(dayName)
                                .font(.caption)
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.mediGlowPrimary)
                                .cornerRadius(6)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color.mediGlowSecondary)
        .cornerRadius(16)
    }
}

// MARK: - Settings Screen
struct SettingsView: View {
    @ObservedObject var store: MedicationStore
    @State private var showingResetAlert = false
    
    var body: some View {
        ZStack {
            Color.mediGlowDark.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    // Statistics Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Statistics")
                            .font(.title2)
                            .foregroundColor(.white)
                        
                        VStack(spacing: 12) {
                            StatisticRow(
                                title: "Current Streak",
                                value: "\(store.streakDays) days",
                                icon: "flame.fill",
                                color: .mediGlowHighlight
                            )
                            
                            StatisticRow(
                                title: "Completion Rate",
                                value: String(format: "%.1f%%", store.completionPercentage),
                                icon: "chart.pie.fill",
                                color: .mediGlowPrimary
                            )
                            
                            StatisticRow(
                                title: "Total Medications",
                                value: "\(store.totalMedications)",
                                icon: "pills.fill",
                                color: .mediGlowAccent
                            )
                            
                            StatisticRow(
                                title: "Completed Today",
                                value: "\(store.completedMedications)",
                                icon: "checkmark.circle.fill",
                                color: .mediGlowPrimary
                            )
                        }
                        .padding()
                        .background(Color.mediGlowSecondary)
                        .cornerRadius(16)
                    }
                    
                    // Actions Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Actions")
                            .font(.title2)
                            .foregroundColor(.white)
                        
                        Button(action: { showingResetAlert = true }) {
                            HStack {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundColor(.mediGlowAccent)
                                Text("Reset Progress")
                                    .foregroundColor(.white)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.gray)
                                    .font(.caption)
                            }
                            .padding()
                            .background(Color.mediGlowSecondary)
                            .cornerRadius(12)
                        }
                    }
                    
                    Spacer(minLength: 50)
                }
                .padding()
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .preferredColorScheme(.dark)
        .alert("Reset Progress", isPresented: $showingResetAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                store.resetProgress()
            }
        } message: {
            Text("This will permanently delete all your medications and reset your statistics. This action cannot be undone.")
        }
    }
}

struct StatisticRow: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundColor(.white)
                Text(value)
                    .font(.title3)
                    .foregroundColor(color)
            }
            
            Spacer()
        }
    }
}

// MARK: - Add/Edit Doctor Screen
struct AddEditDoctorView: View {
    @ObservedObject var store: MedicationStore
    let doctor: Doctor?
    
    @State private var name: String = ""
    @State private var specialty: String = ""
    @State private var phone: String = ""
    @State private var email: String = ""
    @State private var clinic: String = ""
    @State private var officeNumber: String = ""
    @State private var notes: String = ""
    @Environment(\.presentationMode) var presentationMode
    
    var isEditing: Bool { doctor != nil }
    
    var body: some View {
        NavigationView {
            doctorFormContent
        }
        .onAppear {
            if let doctor = doctor {
                name = doctor.name
                specialty = doctor.specialty
                phone = doctor.phone
                email = doctor.email
                clinic = doctor.clinic
                officeNumber = doctor.officeNumber
                notes = doctor.notes
            }
        }
    }
    
    private var doctorFormContent: some View {
        ZStack {
            Color.mediGlowDark.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    doctorFormHeader
                    doctorFormFields
                    Spacer(minLength: 100)
                }
            }
        }
        .navigationTitle(isEditing ? "Edit Doctor" : "Add Doctor")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    presentationMode.wrappedValue.dismiss()
                }
                .foregroundColor(.mediGlowAccent)
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    saveDoctor()
                }
                .foregroundColor(.mediGlowPrimary)
                .disabled(name.isEmpty || specialty.isEmpty)
            }
        }
    }
    
    private var doctorFormHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isEditing ? "Edit Doctor" : "Add New Doctor")
                .font(.title2)
                .foregroundColor(.white)
            Text("Enter doctor information")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.top)
    }
    
    private var doctorFormFields: some View {
        VStack(spacing: 20) {
            CustomTextField(
                title: "Doctor Name",
                text: $name,
                placeholder: "e.g., Dr. Sarah Johnson"
            )
            
            CustomTextField(
                title: "Specialty",
                text: $specialty,
                placeholder: "e.g., Cardiologist"
            )
            
            CustomTextField(
                title: "Phone Number",
                text: $phone,
                placeholder: "e.g., +1 (555) 123-4567"
            )
            
            CustomTextField(
                title: "Email",
                text: $email,
                placeholder: "e.g., doctor@clinic.com"
            )
            
            CustomTextField(
                title: "Clinic/Hospital",
                text: $clinic,
                placeholder: "e.g., Heart Health Center"
            )
            
            CustomTextField(
                title: "Office Number",
                text: $officeNumber,
                placeholder: "e.g., Room 205"
            )
            
            doctorNotesField
        }
        .padding(.horizontal)
    }
    
    private var doctorNotesField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notes")
                .font(.headline)
                .foregroundColor(.white)
            
            TextEditor(text: $notes)
                .frame(minHeight: 80)
                .padding(12)
                .background(Color.mediGlowSecondary)
                .cornerRadius(12)
                .foregroundColor(.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.mediGlowPrimary.opacity(0.3), lineWidth: 1)
                )
        }
    }
    
    private func saveDoctor() {
        if let existingDoctor = doctor {
            var updatedDoctor = existingDoctor
            updatedDoctor.name = name
            updatedDoctor.specialty = specialty
            updatedDoctor.phone = phone
            updatedDoctor.email = email
            updatedDoctor.clinic = clinic
            updatedDoctor.officeNumber = officeNumber
            updatedDoctor.notes = notes
            store.updateDoctor(updatedDoctor)
        } else {
            let newDoctor = Doctor(
                name: name,
                specialty: specialty,
                phone: phone,
                email: email,
                clinic: clinic,
                officeNumber: officeNumber,
                notes: notes
            )
            store.addDoctor(newDoctor)
        }
        
        presentationMode.wrappedValue.dismiss()
    }
}

// MARK: - Doctors List Screen
struct DoctorsListView: View {
    @ObservedObject var store: MedicationStore
    @State private var showingAddDoctor = false
    @State private var selectedDoctor: Doctor?
    
    var body: some View {
        ZStack {
            Color.mediGlowDark.ignoresSafeArea()
            
            ScrollView {
                LazyVStack(spacing: 16) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your Medical Team")
                            .font(.title2)
                            .foregroundColor(.white)
                        Text("Manage your healthcare providers")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.top)
                    
                    // Doctors List
                    ForEach(store.doctors) { doctor in
                        DoctorCard(
                            doctor: doctor,
                            onEdit: { selectedDoctor = doctor },
                            onDelete: { store.deleteDoctor(doctor) }
                        )
                        .padding(.horizontal)
                    }
                    
                    if store.doctors.isEmpty {
                        DoctorsEmptyStateView()
                            .padding(.top, 50)
                    }
                    
                    Spacer(minLength: 100)
                }
            }
        }
        .navigationTitle("Doctors")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    showingAddDoctor = true
                }) {
                    Image(systemName: "plus")
                        .foregroundColor(.mediGlowPrimary)
                }
            }
        }
        .sheet(isPresented: $showingAddDoctor) {
            AddEditDoctorView(store: store, doctor: nil)
        }
        .sheet(item: $selectedDoctor) { doctor in
            AddEditDoctorView(store: store, doctor: doctor)
        }
    }
}

// MARK: - Doctor Card
struct DoctorCard: View {
    let doctor: Doctor
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var showingDeleteAlert = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with name and specialty
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(doctor.name)
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Text(doctor.specialty)
                        .font(.subheadline)
                        .foregroundColor(.mediGlowPrimary)
                }
                
                Spacer()
                
                // Action buttons
                HStack(spacing: 12) {
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .foregroundColor(.mediGlowSecondary)
                    }
                    
                    Button(action: {
                        showingDeleteAlert = true
                    }) {
                        Image(systemName: "trash")
                            .foregroundColor(.mediGlowAccent)
                    }
                }
            }
            
            // Contact information
            VStack(alignment: .leading, spacing: 8) {
                if !doctor.phone.isEmpty {
                    HStack {
                        Image(systemName: "phone.fill")
                            .foregroundColor(.mediGlowPrimary)
                            .frame(width: 20)
                        Text(doctor.phone)
                            .font(.body)
                            .foregroundColor(.white)
                    }
                }
                
                if !doctor.email.isEmpty {
                    HStack {
                        Image(systemName: "envelope.fill")
                            .foregroundColor(.mediGlowPrimary)
                            .frame(width: 20)
                        Text(doctor.email)
                            .font(.body)
                            .foregroundColor(.white)
                    }
                }
                
                if !doctor.clinic.isEmpty {
                    HStack {
                        Image(systemName: "building.2.fill")
                            .foregroundColor(.mediGlowPrimary)
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(doctor.clinic)
                                .font(.body)
                                .foregroundColor(.white)
                            if !doctor.officeNumber.isEmpty {
                                Text(doctor.officeNumber)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                }
                
                if !doctor.notes.isEmpty {
                    HStack(alignment: .top) {
                        Image(systemName: "note.text")
                            .foregroundColor(.mediGlowPrimary)
                            .frame(width: 20)
                        Text(doctor.notes)
                            .font(.caption)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.mediGlowSecondary)
        )
        .alert("Delete Doctor", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    onDelete()
                }
            }
        } message: {
            Text("Are you sure you want to delete \(doctor.name)?")
        }
    }
}

// MARK: - Doctors Empty State
struct DoctorsEmptyStateView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "stethoscope")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No doctors added")
                .font(.title2)
                .foregroundColor(.white)
            
            Text("Add your healthcare providers to keep track of your medical team")
                .font(.body)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

// MARK: - Main App View
struct ContentView: View {
    @StateObject private var store = MedicationStore()
    
    var body: some View {
        Group {
            if store.hasCompletedOnboarding {
                MainTabView(store: store)
            } else {
                NavigationView {
                    OnboardingView(store: store)
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Main Tab View
struct MainTabView: View {
    @ObservedObject var store: MedicationStore
    
    var body: some View {
        TabView {
            NavigationView {
                MedicationsListView(store: store)
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .tabItem {
                Image(systemName: "pills.fill")
                Text("Medications")
            }
            
            NavigationView {
                DoctorsListView(store: store)
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .tabItem {
                Image(systemName: "stethoscope")
                Text("Doctors")
            }
            
            NavigationView {
                SettingsView(store: store)
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .tabItem {
                Image(systemName: "gearshape.fill")
                Text("Settings")
            }
        }
        .accentColor(.mediGlowPrimary)
    }
}

#Preview {
    ContentView()
}


import Foundation
import HealthKit
import Combine

/// Core HealthKit and step-count logic, with lightweight caching.
final class HealthKitManager: ObservableObject {
    // MARK: - Published State
    @Published var allTimeTotal: Double = 0
    @Published var isAuthorized: Bool = false
    @Published var errorMessage: String? = nil
    @Published var isHealthDataAvailable: Bool = true
    @Published var isLoading: Bool = false

    var formattedTotalSteps: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: allTimeTotal)) ?? "0"
    }
    
    // MARK: - Private
    private let healthStore = HKHealthStore()
    private let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount)!
    private let allTimeTotalKey = "AllTimeStepTotal"
    private let lastSyncDateKey = "LastSyncDate"
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init() {
        checkAvailabilityAndAuthorization()
    }
    
    // MARK: - Availability & Authorization
    func checkAvailabilityAndAuthorization() {
        DispatchQueue.main.async {
            self.isHealthDataAvailable = HKHealthStore.isHealthDataAvailable()
        }
        guard HKHealthStore.isHealthDataAvailable() else {
            DispatchQueue.main.async { self.errorMessage = "HealthKit not available on this device." }
            return
        }

        healthStore.getRequestStatusForAuthorization(toShare: [], read: [stepType]) { status, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.errorMessage = "Auth status error: \(error.localizedDescription)"
                }
                // .unnecessary means you already have the needed permissions
                self.isAuthorized = (status == .unnecessary)
            }
        }
    }
    
    /// Requests HealthKit read-only authorization for stepCount.
    func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        healthStore.requestAuthorization(toShare: [], read: [stepType]) { success, error in
            DispatchQueue.main.async {
                if success {
                    // After successful authorization, update isAuthorized to the current state.
                    self.checkAvailabilityAndAuthorization()
                    self.errorMessage = nil
                    self.fetchAllTimeSteps(forceReload: true)
                } else {
                    self.isAuthorized = false
                    self.errorMessage = error?.localizedDescription ?? "Health access denied. See Settings > Privacy > Health."
                }
            }
        }
    }
    
    // MARK: - Step Query and Caching

    /// Fetches all-time step count by always querying from the earliest sample to now.
    /// This removes incremental cached logic and ensures the latest full total is fetched.
    func fetchAllTimeSteps(forceReload: Bool = false) {
        guard isAuthorized else {
            DispatchQueue.main.async { self.errorMessage = "Health data not authorized." }
            return
        }
        isLoading = true
        errorMessage = nil
        let defaults = UserDefaults.standard

        // Always perform a full fetch from a fixed early date (Jan 1, 2000) to now.
        let earliestDate = Date(timeIntervalSince1970: 946684800) // Jan 1, 2000 00:00:00 UTC
        queryStepSum(startDate: earliestDate, endDate: Date()) { sum, err in
            DispatchQueue.main.async {
                if let sum = sum {
                    // Valid sum received: update total and cache
                    self.allTimeTotal = sum
                    defaults.set(sum, forKey: self.allTimeTotalKey)
                    defaults.set(Date(), forKey: self.lastSyncDateKey)
                    self.errorMessage = nil
                } else {
                    // Query failed: keep previous total, set error message
                    if self.allTimeTotal == 0 {
                        self.allTimeTotal = 0
                        self.errorMessage = "No step data available."
                    } else {
                        self.errorMessage = err ?? "Failed to fetch steps (previous total kept)."
                    }
                }
                self.isLoading = false
            }
        }
    }

    /// Queries the sum of steps between start and end date.
    private func queryStepSum(startDate: Date, endDate: Date, completion: @escaping (Double?, String?) -> Void) {
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: [])
        let query = HKStatisticsQuery(quantityType: stepType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, error in
            if let sum = stats?.sumQuantity()?.doubleValue(for: .count()) {
                completion(sum, nil)
            } else {
                completion(nil, error?.localizedDescription)
            }
        }
        healthStore.execute(query)
    }
    
    /// Resets the cache. Used for troubleshooting or if user wants to force refresh.
    func resetCache() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: allTimeTotalKey)
        defaults.removeObject(forKey: lastSyncDateKey)
    }
}


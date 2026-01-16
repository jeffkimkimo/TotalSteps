//
//  ContentView.swift
//  totalsteps
//
//  Created by Jeffkim Kimo on 1/12/26.
//

import SwiftUI
import HealthKit

struct ContentView: View {
    @StateObject private var healthManager = HealthKitManager()
    
    var body: some View {
        VStack(spacing: 32) {
            Spacer(minLength: 40)
            
            Image(systemName: "figure.walk")
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .foregroundStyle(.tint)
                .padding(.bottom, 8)
            
            // Big Steps Number
            Text(healthManager.isAuthorized ? String(format: "%.0f", healthManager.allTimeTotal) : "—")
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("All-time Steps")
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.bottom, 24)
            
            // Connect Health Button (if not authorized)
            if !healthManager.isAuthorized {
                Button {
                    healthManager.requestAuthorization()
                } label: {
                    Label("Connect Health", systemImage: "heart.fill")
                        .font(.title2.bold())
                        .padding(.horizontal, 32)
                        .padding(.vertical, 12)
                        .background(.ultraThickMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.vertical)
            }
            
            // Refresh button (only if authorized)
            if healthManager.isAuthorized {
                Button {
                    healthManager.fetchAllTimeSteps()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.body.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: Capsule())
                }
                .disabled(healthManager.isLoading)
                .padding(.bottom, 8)
            }

            if healthManager.isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .padding(.vertical, 4)
            }
                
            // Status/Error Text
            if let message = healthManager.errorMessage {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
            } else if !healthManager.isAuthorized {
                Text("To see your all-time steps, allow access to Health data.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
            }

            Spacer()
        }
        .padding()
        .onAppear {
            healthManager.checkAvailabilityAndAuthorization()
            if healthManager.isAuthorized {
                healthManager.fetchAllTimeSteps()
            }
        }
    }
}

#Preview {
    ContentView()
}

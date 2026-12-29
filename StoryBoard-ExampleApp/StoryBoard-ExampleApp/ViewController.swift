//
//  ViewController.swift
//  StoryBoard-ExampleApp
//
//  Created by Gokulkrishna raju on 31/01/24.
//

import UIKit
import SurveySparrowSdk
import SwiftUI


// ---- Test hooks for the SpotCheck device tests ---------------------------
// Options come as launch arguments (-ss_email x), like the Android example app's intent extras.
func e2e(_ key: String) -> String? { UserDefaults.standard.string(forKey: key) }
/// The app was started by a device test: without options the hooks below do nothing.
let e2eRun = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain).keys.contains { $0.hasPrefix("ss_") }

/// Appends a line to Documents/ss_e2e.log, which the tests read.
func e2eLog(_ line: String) {
    guard e2eRun else { return }
    NSLog("SS_E2E %@", line)
    let file = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("ss_e2e.log")
    let data = (line.replacingOccurrences(of: "\n", with: " ") + "\n").data(using: .utf8)!
    if let handle = try? FileHandle(forWritingTo: file) {
        handle.seekToEndOfFile(); handle.write(data); try? handle.close()
    } else { try? data.write(to: file) }
}

/// Offline for the SDK's own requests while Documents/ss_e2e_offline exists: a simulator shares the Mac's network.
final class E2EOffline: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        FileManager.default.fileExists(atPath: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("ss_e2e_offline").path)
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)) }
    override func stopLoading() {}
}

/// The window's size and safe rows in points, for the tests that check where the card is drawn.
func e2eWindow() {
    guard e2eRun, let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.windows.first }).first else { return }
    let b = window.bounds, i = window.safeAreaInsets
    let text = "{\"width\":\(b.width),\"height\":\(b.height),\"top\":\(i.top),\"bottom\":\(b.height - i.bottom)}"
    try? text.write(to: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("ss_e2e_window.json"), atomically: true, encoding: .utf8)
}

@available(iOS 15.0, *)
func e2eSpotcheck(email: String? = e2e("ss_email"), token: String? = e2e("ss_token")) -> Spotcheck {
    if e2eRun { URLProtocol.registerClass(E2EOffline.self) }
    var user: [String: Any] = [:]
    user["email"] = email
    user["firstName"] = e2e("ss_first_name")
    user["lastName"] = e2e("ss_last_name")
    user["mobile"] = e2e("ss_mobile")
    var variables: [String: Any] = [:]
    variables["sparrowLang"] = e2e("ss_lang")
    variables["text_var"] = e2e("ss_var_text")
    variables["number_var"] = e2e("ss_var_number").flatMap { Int($0) }
    var custom: [String: Any] = [:]
    custom["plan"] = e2e("ss_cp_plan")
    let domain = e2e("ss_domain") ?? ""
    let target = token ?? ""
    if e2e("ss_no_listener") == "true" {
        return Spotcheck(domainName: domain, targetToken: target, userDetails: user, variables: variables, customProperties: custom, isUIKitApp: true)
    }
    return Spotcheck(domainName: domain, targetToken: target, userDetails: user, variables: variables, customProperties: custom, surveyDelegate: SsDelegate(), isUIKitApp: true)
}

/// "Log in (test)": a known user and, with ss_login_token, another target (SDK-008).
@available(iOS 15.0, *)
func e2eLogin() { spotCheck = e2eSpotcheck(email: e2e("ss_login_email"), token: e2e("ss_login_token") ?? e2e("ss_token")) }

/// trackScreen options from the launch arguments, or nil.
func e2eTrackOptions() -> (user: [String: Any], variables: [String: Any])? {
    guard e2e("ss_opt_email") != nil || e2e("ss_opt_var") != nil else { return nil }
    return (e2e("ss_opt_email").map { ["email": $0] } ?? [:], e2e("ss_opt_var").map { ["text_var": $0] } ?? [:])
}

@available(iOS 15.0, *)
var spotCheck = e2eSpotcheck()

@available(iOS 15.0, *)
class ViewController: UIViewController {
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); e2eWindow() }
    override func viewDidLoad() {
        super.viewDidLoad()
        guard e2e("ss_login_email") != nil else { return }
        let button = UIButton(type: .system, primaryAction: UIAction(title: "Log in (test)") { _ in e2eLogin() })
        button.frame = CGRect(x: 100, y: 120, width: 200, height: 44)
        view.addSubview(button)
    }
}


@available(iOS 15.0, *)
class HomeScreen: UIViewController {
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(true)
        
        if let options = e2eTrackOptions() {
            spotCheck.TrackScreen(screen: "SpotCheckScreen", userDetails: options.user, variables: options.variables)
            return
        }
        spotCheck.TrackScreen(screen: "SpotCheckScreen") {
            trackScreenPassed in
            if trackScreenPassed {
                let hostingController = UIHostingController(rootView: spotCheck)
                hostingController.modalPresentationStyle = .overFullScreen
                hostingController.view.backgroundColor = UIColor.clear
                self.present(hostingController, animated: true, completion: {})
            }
        }
    }
    
    @IBAction func Click(_ sender: UIButton) {
        spotCheck.TrackEvent(onScreen: "PaymentScreen", event: ["MobileClick": []]){
            trackScreenPassed in
            if trackScreenPassed {
                let hostingController = UIHostingController(rootView: spotCheck)
                hostingController.modalPresentationStyle = .overFullScreen
                hostingController.view.backgroundColor = UIColor.clear
                self.present(hostingController, animated: true, completion: {})
            }
        }
    }
}

@available(iOS 15.0, *)
class SettingScreen: UIViewController {
    
    var hostingController: UIHostingController<Spotcheck>?
    
    @IBAction func settingScreenAction(_ sender: UIButton) {
        spotCheck.TrackEvent(onScreen: "SettingScreen", event: ["SettingScreenAction": []]){
            trackScreenPassed in
            if trackScreenPassed {
                let hostingController = UIHostingController(rootView: spotCheck)
                hostingController.modalPresentationStyle = .overFullScreen
                hostingController.view.backgroundColor = UIColor.clear
                self.present(hostingController, animated: true, completion: {})
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let options = e2eTrackOptions() {
            spotCheck.TrackScreen(screen: "SettingScreen", userDetails: options.user, variables: options.variables)
            return
        }
        spotCheck.TrackScreen(screen: "SettingScreen"){
            trackScreenPassed in
            if trackScreenPassed {
                let hostingController = UIHostingController(rootView: spotCheck)
                hostingController.modalPresentationStyle = .overFullScreen
                hostingController.view.backgroundColor = UIColor.clear
                self.present(hostingController, animated: true, completion: {})
            }
        }
    }
    
}

@available(iOS 15.0, *)
class SsDelegate: UIViewController, SsSpotcheckDelegate {
    func handleSurveyResponse(response: [String : AnyObject]) async { e2eLog("Response: \(response)") }
    func handlePartialSubmission(response: [String : AnyObject]) async { e2eLog("Partial Submission: \(response)") }
    func handleSurveyLoaded(response: [String : AnyObject]) async { e2eLog("Loaded: \(response)") }
    func handleCloseButtonTap() async { e2eLog("User closed the SpotChecks") }
}

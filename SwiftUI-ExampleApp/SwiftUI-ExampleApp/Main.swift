//
//  ContentView.swift
//  ExampleApp
//
//  Created by Gokulkrishna Raju on 05/01/24.
//


import SwiftUI
import SurveySparrowSdk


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
        return Spotcheck(domainName: domain, targetToken: target, userDetails: user, variables: variables, customProperties: custom)
    }
    return Spotcheck(domainName: domain, targetToken: target, userDetails: user, variables: variables, customProperties: custom, surveyDelegate: SsDelegate())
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

@main
@available(iOS 15.0, *)
struct ExampleApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

@available(iOS 15.0, *)
struct ContentView: View {
    
    @State private var isModalPresented : Bool = false
    @State private var showEmbedSurvey : Bool = false
    @State private var isValidationPresented : Bool = false
    @State private var scrollOffset: CGFloat = 0
    
    @State private var domain: String = e2e("ss_domain") ?? "<account-domain>"
    @State private var token: String = e2e("ss_classic_token") ?? "<sdk-token>"
    let properties: [String: Any] = [
        "sparrowLang": e2e("ss_classic_lang") ?? "",
        "isCloseButtonEnabled" : true
    ]
    
    var params: [String:String] = {
        let email = e2e("ss_classic_email") ?? "email@surveysparrow.com"
        var params = email == "none" ? [:] : ["emailaddress": email, "email": email]
        params["url"] = e2e("ss_classic_url")
        return params
    }()
    @State private var logins = 0
    
    var body: some View {
        ZStack {
            NavigationView {
                ScrollView {
                    if e2e("ss_login_email") != nil {
                        Button("Log in (test)") { e2eLogin(); logins += 1 }.padding(.top, 20)
                    }
                    NavigationLink(destination: HomeScreen()) {
                        Text("HomeScreen")
                    }.padding().padding(.top,60)
                    NavigationLink(destination: NetworkScreen()) {
                        Text("NetworkScreen")
                    }
                    if e2e("ss_classic_schedule_ms") != nil {
                        Button("Schedule Survey (test)") { e2eScheduleSurvey(domain: domain, token: token, params: params) }.padding(.top, 20)
                    }
                    Button{
                        isModalPresented = true
                    } label:{
                        Text("Show Full Screen Survey")
                    }.padding()
                    Button{
                        FullScreenSurveyWithValidation(domain: domain, token: token, properties: properties, params: params).startFullScreenSurveyWithValidation()
                    } label:{
                        Text("Show Full Screen Survey with Validation")
                    }.padding()
                    Button{
                        showEmbedSurvey.toggle()
                    }label: {
                        Text("Show Embed Survey")
                    }
                    Spacer()
                    EmbeddedSurveyView(isSurveyActive: $showEmbedSurvey, domain: domain, token: token, params: params, properties: properties)
                        .frame(height: 400)
                }.sheet(isPresented: $isModalPresented) {
                    FullScreenSurveyView(domain: domain, token: token, params: params, properties: properties)
                }.background(spotCheck.navControllerFinder) // Required: nav listener; dismisses spot check on push/pop
            }.navigationViewStyle(StackNavigationViewStyle()) // Required: stack style so the nav bar stays visible
            spotCheck.id(logins)
        }.onAppear
            {e2eWindow(); spotCheck.TrackScreen(screen: "homescreens")}
        
    }
}

//@available(iOS 15.0, *)
//#Preview{
//    ContentView()
//}

@available(iOS 15.0, *)
struct CustomTextField: View {
    var placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(placeholder, text: $text)
            .padding(.vertical, 10)
            .overlay(
                VStack {
                    Spacer()
                    Rectangle()
                        .frame(height: 1)
                        .foregroundColor(Color.secondary)
                }
            )
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            .padding(.horizontal)
    }
}

@available(iOS 15.0, *)
class SsDelegate: UIViewController, SsSpotcheckDelegate {
    func handleSurveyResponse(response: [String : AnyObject]) async { e2eLog("Response: \(response)") }
    func handlePartialSubmission(response: [String : AnyObject]) async { e2eLog("Partial Submission: \(response)") }
    func handleSurveyLoaded(response: [String : AnyObject]) async { e2eLog("Loaded: \(response)") }
    func handleCloseButtonTap() async { e2eLog("User closed the SpotChecks") }
}

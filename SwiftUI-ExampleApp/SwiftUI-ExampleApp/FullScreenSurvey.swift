//
//  FullScreenSurvey.swift
//  Example
//
//  Created by Gokulkrishna Raju on 26/12/23.
//

import SwiftUI
import SurveySparrowSdk

class SurveyDelegate: SsSurveyDelegate {
    func handleCloseButtonTap() { e2eLog("Classic close") }

    func handleSurveyResponse(response: [String: AnyObject]) { e2eLog("Classic response: \(response)") }

    func handleSurveyLoaded(response: [String: AnyObject]) { e2eLog("Classic loaded: \(response)") }

    func handleSurveyValidation(response: [String: AnyObject]) { e2eLog("Classic validation: \(response)") }
}

struct FullScreenSurveyView: UIViewControllerRepresentable {
    
    var domain: String
    var token: String
    let params: [String: String]
    let properties: [String: Any]
    
    @State private var isSurveyLoaded: Bool = false

    func makeUIViewController(context: Context) -> SsSurveyViewController{
        let ssSurveyViewController = SsSurveyViewController()
        ssSurveyViewController.domain = domain
        ssSurveyViewController.token = token
        ssSurveyViewController.params = params
        ssSurveyViewController.properties = properties
        ssSurveyViewController.getSurveyLoadedResponse = true
        if e2e("ss_classic_nps") == "true" { ssSurveyViewController.surveyType = .NPS }
        ssSurveyViewController.surveyDelegate = SurveyDelegate()
        return ssSurveyViewController
    }

    func updateUIViewController(_ uiViewController: SsSurveyViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        return Coordinator()
    }
}

struct FullScreenSurveyWithValidation {
    
    let domain: String?
    let token: String?
    let properties: [String: Any]
    let params: [String: String]?

    func startFullScreenSurveyWithValidation() {
           if let parentViewController = UIApplication.shared.windows.first?.rootViewController {
               SsSurveyView(properties: properties).loadFullscreenSurvey(parent: parentViewController, delegate: SurveyDelegate(), domain: domain, token: token, params: params)
           }
       }
}


// ---- Test hook for the SpotCheck device tests: scheduled classic survey ----
var e2eScheduled: SurveySparrow?
func e2eScheduleSurvey(domain: String, token: String, params: [String: String]) {
    guard let ms = e2e("ss_classic_schedule_ms").flatMap({ Int64($0) }), let root = UIApplication.shared.windows.first?.rootViewController else { return }
    let first = e2eScheduled == nil
    let survey = e2eScheduled ?? SurveySparrow(domain: domain, token: token, properties: [:])
    e2eScheduled = survey
    survey.params = params
    survey.startAfter = ms
    survey.repeatInterval = ms
    survey.getSurveyLoadedResponse = true
    survey.surveyDelegate = e2eScheduleDelegate
    if first && e2e("ss_classic_clear") == "true" { survey.clearSchedule() }
    survey.scheduleSurvey(parent: root)
    e2eLog("Classic schedule called")
}
let e2eScheduleDelegate = SurveyDelegate()

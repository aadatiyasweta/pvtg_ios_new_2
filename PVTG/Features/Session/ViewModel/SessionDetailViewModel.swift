//
//  SessionDetailViewModel.swift
//  PVTG
//
//  Created by Test Machine on 13/01/21.
//  Copyright © 2021 ShubhamMacmini. All rights reserved.
//

import UIKit
import Alamofire
import Stripe
import StoreKit

protocol GetResponse: AnyObject{
    func reloadData()
    func bookingSuccess()
    func allTicketsSold()
    func reloadTime()
    func sessionTimeDetail()
    func refundAPiResponse()
    func soldTicketResponse()
}
protocol GetBookingResponse: AnyObject{
    func bookingSuccess()
}
class SessionDetailViewModel: BaseVm {
    
    //MARK: - Properties
    var model: SessionDetailResult?
    weak var delegate: GetResponse?
    weak var bookingDelegate: GetBookingResponse?
    var timeArr: AllTimeBase?
    var availableTickets: GetTicketResult?
    var arrPayments:[GetAllPaymentDetailsData]?
    var customModel : CustomBokingModel?
    var sessionName = ""
    var sessionDesc = ""
    var chargeId = ""
    var cancellSuccesClosure:() -> (Void) = {   }
    var cancelResultClosure: (Bool) -> Void = { _ in }
    var rescheduleSuccesClosure:() -> (Void) = {   }
    var rescheduleErrorClosure:() -> (Void) = {   }
    //MARK: - SESSION DETAIL API
    func sessionDtailApi(user_id: String, session_id: String, latitude: String, longitude: String, top_search: String,bookingId : String) {
        let date = Date().dateInString()
        let prams : [String : Any] = ["user_id": user_id, "session_id": session_id, "latitude": latitude, "longitude": longitude, "top_search": top_search,"currentdatetime" : date,"language" : SaveToDefaults().getAppLang() ?? "en","booking_id" : bookingId]
        self.show()
        api_manager.GETApi(sessionDetailApi(), param: prams, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                if json["statusCode"] == 200 {
                    let data = try? json["result"].rawData()
                    let jsonDecoder = JSONDecoder()
                    let model = try? jsonDecoder.decode(SessionDetailResult.self, from: data ?? Data())
                    self.model = model
                    self.delegate?.reloadData()
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    //Api Ticket Avilability (user_id: userid, session_id: id, ticket: "\(tempTkt)", booking_date: self.selectedDate, booking_from_time: fromtime, booking_to_time: toTime, paid_amount: amt, schedule_time_id: timeId)
    func checkTicketAvailabilityApi(user_id: String, session_id: String, latitude: String, longitude: String, ticket: String, booking_date: String, booking_from_time: String, booking_to_time: String, paid_amount: String, schedule_time_id: String,offeredTypeId : String, timeZoneId: String? = nil) {
        self.show()
        api_manager.GETApi(check_ticketApi(user_id: user_id, ticket: ticket, schedule_time_id: schedule_time_id), param: nil, header: header()) { [self] (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    
                    self.customModel = CustomBokingModel.init(user_id: user_id, session_id: session_id, latitude: latitude, longitude: longitude, booking_date: booking_date, booking_from_time: booking_from_time, booking_to_time: booking_to_time, paid_amount: paid_amount, schedule_time_id: schedule_time_id, offeredTypeId: offeredTypeId,sessionName: self.sessionName,sessionDesc: self.sessionDesc, timeZoneId: timeZoneId)
                    self.delegate?.bookingSuccess()
                    
                }else if json["statusCode"] == 300 {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                    self.delegate?.soldTicketResponse()
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    //MARK: - GET TICKET DATA API
    func getTicketDataApi(user_id: String, session_id: String, schedule_time_id: String) {
        api_manager.GETApi(ticketDataApi(user_id: user_id,  session_id: session_id, schedule_time_id: schedule_time_id), param: nil, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    let data = try? json["result"].rawData()
                    let jsonDecoder = JSONDecoder()
                    let model = try? jsonDecoder.decode(GetTicketResult.self, from: data ?? Data())
                    self.availableTickets = model
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    //MARK: - METHOD TO GET ALL PAYMENTS
    func getAllPayments(user_id: String,completionHandler:@escaping()->()) {
        api_manager.GETApi(getAllPaymentDetailsUrl(user_id: user_id), param: nil, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    let data = try? json["result"].rawData()
                    let jsonDecoder = JSONDecoder()
                    let model = try? jsonDecoder.decode([GetAllPaymentDetailsData].self, from: data ?? Data())
                    self.arrPayments = model
                    if(self.arrPayments?.count != 0){
                        completionHandler()
                    }
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    //MARK: - MAKE PAYMENT FROM STRIPE API
    func makePAymentStripe(user_id: String, stripeytoken: String,ammount : String,currency:String,email:String,token:String,sessionId:String,completionHandler:@escaping(String)->()) {
#if DEBUG
        guard let units = Int(ammount) else {
            showAlert(strTitle: somethingWentWrongMessage)
            return
        }
        var request = URLRequest(url: URL(string: "https://api.stripe.com/v1/charges")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(stripeSecretKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = "amount=\(units * 100)&currency=\(currency.lowercased())&source=\(stripeytoken)&description=Debug%20test%20booking".data(using: .utf8)
        self.show()
        URLSession.shared.dataTask(with: request) { data, _, _ in
            let json = (try? JSONSerialization.jsonObject(with: data ?? Data())) as? [String: Any]
            DispatchQueue.main.async {
                self.dismiss()
                if let chargeId = json?["id"] as? String, json?["status"] as? String == "succeeded" {
                    completionHandler(chargeId)
                } else {
                    let error = json?["error"] as? [String: Any]
                    showAlert(strTitle: error?["message"] as? String ?? somethingWentWrongMessage)
                }
            }
        }.resume()
#else
        self.show()
        let param : [String:Any] = ["user_id" : user_id,"amount":ammount,"stripeytoken":stripeytoken,"currency":currency,"email":email,"token":token,"session_id":sessionId]
        api_manager.POSTApi(makePaymentUsingStripe(), param: param, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    print(json)
                    completionHandler(json["transaction_id"].string ?? "")
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
#endif
    }
    //MARK: - TIMING ARRAY PF SPECIFIC DATA API
    func timingArrayOfSpecificDateApi(user_id: String, schedule_id: String, isloader: Bool, session_type_id:String, session_type : String, selecteddate:String) {
        let prams : [String : Any] = ["user_id": user_id, "schedule_id": schedule_id,"session_type_id": session_type_id,"currenttimezone" : TimeZone.current.identifier,"language" : SaveToDefaults().getAppLang() ?? "en","session_type" : session_type,"date":selecteddate]
        if isloader {
            self.dismiss()
        } else {
            self.show()
        }
        api_manager.GETApi(session_time_detail(), param: prams, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    // let data = try? json["result"].rawData()
                    let jsonDecoder = JSONDecoder()
                    let model = try? jsonDecoder.decode(AllTimeBase.self, from: json.rawData())
                    self.timeArr = model
                    self.delegate?.sessionTimeDetail()
                    // self.delegate?.reloadData()
                    
                } else if json["statusCode"] == 400 {
                    self.delegate?.reloadTime()
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    
    //MARK: - METHOD TO CANCEL SESSION API
    func sessionCancelApi(user_id: String, session_id: String,booking_id : String,isFromPartial : Bool , paymentId: String,ammount : String, chargeid : String) {
        self.show()
        let param : [String:Any] = ["user_id" : user_id , "session_id" : session_id,"booking_id":booking_id]
        api_manager.POSTApi(sessionCancelApiUrl(), param: param, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    self.cancelResultClosure(true)
                    // Late cancellation (less than 2 hours before the session) keeps the 15% late fee
                    if isFromPartial {
                        self.stripePartialRefundAPI(chargeID: chargeid, lateFeePercent: lateCancellationFeePercent)
                    } else {
                        self.stripeRefundAPI(chargeID: chargeid)
                    }
                    //showAlert(strTitle: "Session cancelled successfully.")
                    
                }
                else {
                    self.cancelResultClosure(false)
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                self.cancelResultClosure(false)
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    //MARK: - STRIPE REFUND API
    private var stripeRefundHeaders: [String: String] {
#if DEBUG
        let refundSecretKey = stripeSecretKey // development
#else
        let refundSecretKey = stripeLiveSecretKey // live
#endif
        return ["Authorization": "Bearer \(refundSecretKey)"]
    }

    // Refunds the charge minus the late fee.
    // Reads the real charged amount from Stripe (in the currency's smallest unit), so points,
    // discounts and currency decimals are already included and the fee is exactly 15% of what was paid.
    func stripePartialRefundAPI(chargeID: String, lateFeePercent: Double) {
        self.show()
        api_manager.GETApi(stripeChargeUrl(chargeID: chargeID), param: nil, header: stripeRefundHeaders) { (response, err, code) in
            guard let json = response, let charged = json["amount"].int else {
                self.dismiss()
                showAlert(strTitle: somethingWentWrongMessage)
                return
            }
            let alreadyRefunded = json["amount_refunded"].int ?? 0
            // Round the refund down so the fee kept is never less than 15%
            let refundAmount = min(Int((Double(charged) * (100 - lateFeePercent) / 100).rounded(.down)), charged - alreadyRefunded)
            guard refundAmount > 0 else {
                self.dismiss()
                self.cancellSuccesClosure()
                self.delegate?.refundAPiResponse()
                NotificationCenter.default.post(name: .notificationsChanged, object: nil)
                return
            }
            self.stripeRefundAPI(chargeID: chargeID, amount: refundAmount)
        }
    }

    // amount: in the currency's smallest unit; nil refunds the full charge
    func stripeRefundAPI(chargeID:String, amount: Int? = nil) {
        self.show()
        let headers = stripeRefundHeaders
        var param : [String:Any] = ["charge" : chargeID]
        if let amount = amount {
            param["amount"] = amount
        }
        api_manager.POSTApi(refundPaymentUsingStripe(), param: param, header: headers) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["status"] == "succeeded" {
                    print("success")
                    self.cancellSuccesClosure()
                    self.delegate?.refundAPiResponse()
                    NotificationCenter.default.post(name: .notificationsChanged, object: nil)
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    //MARK: - SESSION BOOKING API
    func sessionBookingApi(user_id: String, session_id: String, ticket: String, booking_date: String, booking_from_time: String, booking_to_time: String, paid_amount: String, schedule_time_id: String,points : String,session_type_id : String? = "",paymentId : String,session_time_minute : String, selectedSessionSTr : String, timeZoneId: String? = nil) {
        var prams = [String : Any]()
        // booking_date/booking_from_time are in the session's time zone (the slot's currenttimezone),
        // so convert from that zone; this is correct across daylight saving and midnight
        let utcStart = bookingStartInUTC(date: booking_date, time: booking_from_time, timeZone: sessionTimeZone(timeZoneId))
        if session_type_id ?? "" == ""{
            prams = ["user_id": user_id, "session_id": session_id, "ticket": ticket, "booking_date": booking_date, "booking_from_time": booking_from_time, "booking_to_time": booking_to_time, "paid_amount": paid_amount, "schedule_time_id": schedule_time_id,"points" : points,"booking_convert_time" : utcStart?.time ?? "","language" : SaveToDefaults().getAppLang() ?? "en","payment_id" : paymentId,"session_type_id" : session_type_id ?? "","session_time_minute" : session_time_minute,"session_type" : selectedSessionSTr]
        }else{
            prams = ["user_id": user_id, "session_id": session_id, "ticket": ticket, "booking_date": booking_date, "booking_from_time": booking_from_time, "booking_to_time": booking_to_time, "paid_amount": paid_amount, "schedule_time_id": schedule_time_id,"points" : points,"booking_convert_time" : utcStart?.time ?? "","language" : SaveToDefaults().getAppLang() ?? "en","session_type_id" : session_type_id ?? "","payment_id" : paymentId,"session_time_minute" : session_time_minute,"session_type" : selectedSessionSTr]
        }
        // New fields so the server knows the full UTC moment, not just the time (ignored until the server uses them)
        prams["booking_convert_date"] = utcStart?.date ?? ""
        prams["booking_utc_datetime"] = utcStart?.iso8601 ?? ""
        prams["currenttimezone"] = TimeZone.current.identifier
        prams["session_timezone"] = sessionTimeZone(timeZoneId).identifier

        print(prams)
        self.show()
        api_manager.POSTApi(sessionBookingUrl(), param: prams, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    // Ask for an App Store rating in the window scene the user is looking at
                    if let scene = UIApplication.shared.getKeyWindow()?.windowScene {
                        SKStoreReviewController.requestReview(in: scene)
                    }
                    self.bookingDelegate?.bookingSuccess()
                    NotificationCenter.default.post(name: .notificationsChanged, object: nil)
                    
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
    
    //MARK: - RESCHEDULE SESSION BOOKING API
    func sessionRescheduleApi(user_id: String, session_id: String, booking_id: String, booking_date: String, booking_from_time: String, booking_to_time: String, schedule_time_id: String,session_type_id : String? = "",rescheduleCount : String,session_time_minute : String,selectedSessionSTr : String, timeZoneId: String? = nil) {
        var prams = [String : Any]()
        prams = ["user_id": user_id, "session_id": session_id, "reschedule_count": rescheduleCount, "booking_date": booking_date, "booking_from_time": booking_from_time, "booking_to_time": booking_to_time, "schedule_time_id": schedule_time_id,"booking_id": booking_id,"session_type_id":self.model?.session_type?[0].session_type_id ?? "" ,"language" : SaveToDefaults().getAppLang() ?? "en","session_time_minute" : session_time_minute,"session_type" : selectedSessionSTr]
        // Same UTC fields as a new booking, so the server can update the booking's UTC start time
        let utcStart = bookingStartInUTC(date: booking_date, time: booking_from_time, timeZone: sessionTimeZone(timeZoneId))
        prams["booking_convert_time"] = utcStart?.time ?? ""
        prams["booking_convert_date"] = utcStart?.date ?? ""
        prams["booking_utc_datetime"] = utcStart?.iso8601 ?? ""
        prams["currenttimezone"] = TimeZone.current.identifier
        prams["session_timezone"] = sessionTimeZone(timeZoneId).identifier
        print(prams)
        self.show()
        api_manager.POSTApi(rescheduleSessionApiUrl(), param: prams, header: header()) { (response, err, code) in
            self.dismiss()
            if let json = response{
                debugPrint(json)
                if json["statusCode"] == 200 {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                    self.rescheduleSuccesClosure()
                }
                else {
                    showAlert(strTitle: json["APICODERESULT"].string ?? somethingWentWrongMessage)
                    self.rescheduleErrorClosure()
                }
            }else{
                showAlert(strTitle: somethingWentWrongMessage)
            }
        }
    }
}

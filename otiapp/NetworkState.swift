//
//  NetworkState.swift
//  otiapp
//
//  Created by Mikael De Geer on 2019-08-27.
//  Copyright © 2019 MDG Technology AB. All rights reserved.
//

import Foundation
import Alamofire

class NetworkState {
    class func isConnected() ->Bool {
        return NetworkReachabilityManager()!.isReachable
    }
    class func isWifiConnected() ->Bool {
        return NetworkReachabilityManager()!.isReachableOnEthernetOrWiFi
    }
}

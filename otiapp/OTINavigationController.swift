//
//  OTINavigationController.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-11-22.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit

class OTINavigationController: UINavigationController {

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
    }
    
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }
    
    override open var shouldAutorotate: Bool {
        
        if UIDevice.current.model == "iPhone" {
            return false
        } else {
            return true
        }
    }
    
    override open var supportedInterfaceOrientations: UIInterfaceOrientationMask {

        if UIDevice.current.model == "iPhone" {
            return .portrait
        }
        return .all
    }
    
    override open var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation {
        return .portrait
    }
}



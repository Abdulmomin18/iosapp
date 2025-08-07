//
//  OTIVideo.swift
//  otiapp
//
//  Created by Mikael De Geer on 2018-02-20.
//  Copyright © 2018 MDG Technology AB. All rights reserved.
//

import Foundation

class OTIVideo : NSObject {
 
    var fileName : String? = nil
    var displayName : String? = nil
    var date : Date? = nil
    var existsLocally : Bool = false
    var strokeType : StrokeType? = nil

    // MARK: - Helpers
    func editFileName(fileName: String) -> String {

        let fileName = fileName
        var displayString = fileName.replacingOccurrences(of: "_", with: " ")
        displayString = displayString.replacingOccurrences(of: ".mp4", with: "")
        displayString = displayString.replacingOccurrences(of: ".m4v", with: "")

        return displayString
    }
    
    func deleteLocalVideo() {
        
        let fileManager = FileManager.default
        guard let videoUrl = fileManager.urlForVideoFile(videoItem: self)
            else {
//                print("returning at guard videoUrl")
                return
        }
        do {
            try fileManager.removeItem(at: videoUrl)
        } catch  {
            print("Could not delete file (file was found): \(error)")
        }
    }
}

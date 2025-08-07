//
//  VideoReview.swift
//  otiapp
//
//  Created by Mikael De Geer on 2017-12-08.
//  Copyright © 2017 MDG Technology AB. All rights reserved.
//

import Foundation

class VideoReview : OTIVideo, NSCoding {
    
    struct Keys {
        static let FileName = "kFileName"
        static let DisplayName = "kDisplayName"
        static let Date = "kDate"
        static let ExistsLocally = "kExistsLocally"
        static let Shown = "kShown"
    }
    
    let videoType = VideoType.VideoReview
    var shown : Bool = false
    
    init(date: Date, fileName: String?) {
        super.init()
        self.date = date
        self.fileName = fileName
        self.displayName = editFileName(fileName: fileName!)
        self.shown = false
        self.existsLocally = true
    }
    
    // MARK: - Archiving
    func encode(with aCoder: NSCoder) {
        aCoder.encode(fileName, forKey: Keys.FileName)
        aCoder.encode(displayName, forKey: Keys.DisplayName)
        aCoder.encode(date, forKey: Keys.Date)
        aCoder.encode(shown, forKey: Keys.Shown)
        aCoder.encode(existsLocally, forKey: Keys.ExistsLocally)
    }
    
    required init(coder unarchiver: NSCoder) {
        super.init()
        fileName = unarchiver.decodeObject(forKey: Keys.FileName) as! String?
        displayName = unarchiver.decodeObject(forKey: Keys.DisplayName) as? String
        date = unarchiver.decodeObject(forKey: Keys.Date) as? Date
        shown = Bool(unarchiver.decodeBool(forKey: Keys.Shown))
        existsLocally = Bool(unarchiver.decodeBool(forKey: Keys.ExistsLocally))
    }
}

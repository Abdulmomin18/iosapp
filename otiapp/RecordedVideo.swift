//
//  RecordedVideo.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-12-13.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import Foundation

class RecordedVideo : OTIVideo, NSCoding {
    
    struct Keys {
        static let FileName = "kFileName"
        static let DisplayName = "kDisplayName"
        static let Date = "kDate"
        static let Uploaded = "kUploaded"
        static let StrokeType = "kStrokeType"
    }
    
    var uploaded : Bool = false
    
    init(date: Date, fileName: String?) {
        super.init()
        self.date = date
        self.fileName = fileName
        self.displayName = editFileName(fileName: fileName!)
        self.uploaded = false
    }
    
    // MARK: - Archiving
    func encode(with aCoder: NSCoder) {
        aCoder.encode(fileName, forKey: Keys.FileName)
        aCoder.encode(displayName, forKey: Keys.DisplayName)
        aCoder.encode(date, forKey: Keys.Date)
        aCoder.encode(uploaded, forKey: Keys.Uploaded)
        aCoder.encode(strokeType, forKey: Keys.StrokeType)
    }
    
    required init(coder unarchiver: NSCoder) {
        super.init()
        fileName = unarchiver.decodeObject(forKey: Keys.FileName) as! String?
        displayName = unarchiver.decodeObject(forKey: Keys.DisplayName) as? String
        date = unarchiver.decodeObject(forKey: Keys.Date) as? Date
        uploaded = Bool(unarchiver.decodeBool(forKey: Keys.Uploaded))
        strokeType = unarchiver.decodeObject(forKey: Keys.StrokeType) as? StrokeType
    }
}

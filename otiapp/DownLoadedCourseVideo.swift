//
//  DownLoadedCourseVideo.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-12-16.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import Foundation

class DownLoadedCourseVideo : OTIVideo, NSCoding {
    
    struct Keys {
        static let FileName = "kFileName"
        static let DisplayName = "kDisplayName"
        static let Date = "kDate"
        static let Status = "kStatus"
    }
    
    var status : Status = Status.Unknown
    
    init(date: Date, fileName: String?) {
        super.init()
        self.date = date
        self.fileName = fileName
        self.displayName = editFileName(fileName: fileName!)
    }
    
    // MARK: - Archiving
    func encode(with aCoder: NSCoder) {
        aCoder.encode(fileName, forKey: Keys.FileName)
        aCoder.encode(displayName, forKey: Keys.DisplayName)
        aCoder.encode(date, forKey: Keys.Date)
        aCoder.encode(status.rawValue, forKey: Keys.Status)
    }
    
    required init(coder unarchiver: NSCoder) {
        super.init()
        fileName = unarchiver.decodeObject(forKey: Keys.FileName) as! String?
        displayName = unarchiver.decodeObject(forKey: Keys.DisplayName) as? String
        date = unarchiver.decodeObject(forKey: Keys.Date) as? Date
        status = Status(rawValue: unarchiver.decodeObject(forKey: Keys.Status) as! String)!
    }
}

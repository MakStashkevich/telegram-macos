// swift-tools-version:5.9
import PackageDescription
let package = Package(name:"libphonenumber",
    products:[.library(name:"libphonenumber",targets:["libphonenumber"])],
    targets:[
        .target(name:"PhoneBridge",linkerSettings:[.linkedLibrary("phonenumber")]),
        .target(name:"libphonenumber",dependencies:["PhoneBridge"]),
        .testTarget(name:"PhoneTests",dependencies:["libphonenumber"])
    ],cxxLanguageStandard:.cxx17)

import LoomCompiler
enum LoomCatalog {
    static func read(_ path:String) throws -> [String:String] {
        try JSONDecoder().decode([String:String].self,from:Data(contentsOf:URL(fileURLWithPath:path)))
    }
    static func verify(_ index:String, _ preludePath:String) throws {
        let prelude = try Prelude(URL(fileURLWithPath:preludePath))
        let files = try read(index)
        var errors = 0, modules = 0
        for key in files.keys.sorted() {
            let file = URL(fileURLWithPath:files[key]!)
            let folder = file.deletingLastPathComponent()
            do {
                let source = try String(contentsOf:file,encoding:.utf8)
                func check(_ input:String) throws {
                    _ = try LoomCompiler.compile(input,prelude:prelude.text,libraries:prelude.libraries,
                    resources:LoomSVG.fileResolver(base:folder),modules:LoomScreenBuild.moduleFiles(root:folder),sourceID:file.path)
                }
                do { try check(source) }
                catch where String(describing:error) == "0:0: no views" {
                    // A module needs a root view for the screen compiler.
                    try check(source + "\nSpacer()\n")
                    modules += 1
                }
            } catch {
                errors += 1
                print("FAIL",key,String(describing:error).prefix(220))
            }
        }
        print("Pages",files.count-errors-modules,"modules with probe",modules,"errors",errors)
        if errors != 0 { throw Failure("Loom compilation errors: \(errors)") }
    }
}

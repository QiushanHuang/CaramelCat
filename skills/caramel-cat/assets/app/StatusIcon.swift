import AppKit

enum CaramelSymbol {
    // A template glyph drawn at the menu bar's backing resolution.
    static func menuIcon()->NSImage {
        let grid = [
            "                ### ",
            "               #####",
            " #       #     ## ##",
            " ##     ##        ##",
            " #########       ###",
            "###########     ### ",
            "##  ###  ##     ##  ",
            "##  ###  ##    ###  ",
            "##### #####    ##   ",
            " #########    ###   ",
            "  ########## ###    ",
            "   ############     ",
            "   ###########      ",
            "   ### ######       ",
            "   ### ######       ",
            "  #### #######      "
        ]
        let image=NSImage(size:NSSize(width:20,height:16),flipped:false){rect in
            NSColor.black.setFill()
            NSGraphicsContext.current?.shouldAntialias=false
            for (y,row) in grid.enumerated(){
                for (x,ch) in row.enumerated() where ch=="#" {
                    NSRect(x:CGFloat(x),y:CGFloat(15-y),width:1,height:1).fill()
                }
            }
            return true
        }
        image.isTemplate=true
        image.accessibilityDescription="\(CatStore.displayName)"
        return image
    }
}

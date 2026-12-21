import XCTest
@testable import LumaCleanCore

final class DuplicateSafetyTests: IsolatedLumaTestCase {
    
    func testOriginalCopyCannotBeSelected() {
        let originalItem = LumaDuplicateItem(
            url: URL(fileURLWithPath: "/tmp/original.txt"),
            size: 1024,
            modificationDate: Date(timeIntervalSince1970: 1000), inode: 1,
            isSelected: false,
            isOriginal: true
        )
        
        let duplicateItem = LumaDuplicateItem(
            url: URL(fileURLWithPath: "/tmp/copy.txt"),
            size: 1024,
            modificationDate: Date(timeIntervalSince1970: 2000), inode: 2,
            isSelected: true,
            isOriginal: false
        )
        
        let group = LumaDuplicateGroup(
            hash: "abc123hash",
            fileSize: 1024,
            items: [originalItem, duplicateItem]
        )
        
        // Comprobar invariante: el original nunca se puede seleccionar
        XCTAssertFalse(group.canSelect(item: originalItem))
        
        // Comprobar que el original está marcado como no seleccionado
        XCTAssertFalse(originalItem.isSelected)
        XCTAssertTrue(originalItem.isOriginal)
    }
    
    func testGroupCannotHaveAllItemsSelected() {
        var item1 = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/1.txt"), size: 500, modificationDate: Date(), inode: 1, isSelected: false, isOriginal: true)
        var item2 = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/2.txt"), size: 500, modificationDate: Date(), inode: 2, isSelected: true, isOriginal: false)
        var item3 = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/3.txt"), size: 500, modificationDate: Date(), inode: 3, isSelected: false, isOriginal: false)
        
        var group = LumaDuplicateGroup(hash: "dummy", fileSize: 500, items: [item1, item2, item3])
        
        // Puede seleccionar item3 porque aún queda item1
        XCTAssertTrue(group.canSelect(item: item3))
        
        // Si seleccionamos item3, ahora hay 2 seleccionados de 3
        item3.isSelected = true
        group.items = [item1, item2, item3]
        
        // Intentar seleccionar item1 debe fallar
        XCTAssertFalse(group.canSelect(item: item1))
    }
}

import XCTest
@testable import SpogMacCore

final class TeachersTests: XCTestCase {
    
    func testAssignmentKindDisplayTitle() throws {
        let ru = AppLanguage.ru
        let en = AppLanguage.en
        
        XCTAssertEqual(AssignmentKind.lab.displayTitle(for: ru), "Лабораторная")
        XCTAssertEqual(AssignmentKind.lab.displayTitle(for: en), "Lab")
        XCTAssertEqual(AssignmentKind.practice.displayTitle(for: ru), "Практическая")
        XCTAssertEqual(AssignmentKind.practice.displayTitle(for: en), "Practice")
        XCTAssertEqual(AssignmentKind.homework.displayTitle(for: ru), "Домашняя")
        XCTAssertEqual(AssignmentKind.homework.displayTitle(for: en), "Homework")
        XCTAssertEqual(AssignmentKind.coursework.displayTitle(for: ru), "Курсовая")
        XCTAssertEqual(AssignmentKind.coursework.displayTitle(for: en), "Coursework")
        XCTAssertEqual(AssignmentKind.project.displayTitle(for: ru), "Проект")
        XCTAssertEqual(AssignmentKind.project.displayTitle(for: en), "Project")
        XCTAssertEqual(AssignmentKind.test.displayTitle(for: ru), "Тест")
        XCTAssertEqual(AssignmentKind.test.displayTitle(for: en), "Test")
        XCTAssertEqual(AssignmentKind.exam.displayTitle(for: ru), "Экзамен")
        XCTAssertEqual(AssignmentKind.exam.displayTitle(for: en), "Exam")
        XCTAssertEqual(AssignmentKind.other.displayTitle(for: ru), "Другое")
        XCTAssertEqual(AssignmentKind.other.displayTitle(for: en), "Other")
    }
    
    func testAssignmentKindSymbolName() throws {
        XCTAssertEqual(AssignmentKind.lab.symbolName, "flask.fill")
        XCTAssertEqual(AssignmentKind.practice.symbolName, "pencil.and.outline")
        XCTAssertEqual(AssignmentKind.homework.symbolName, "house.fill")
        XCTAssertEqual(AssignmentKind.coursework.symbolName, "doc.text.fill")
        XCTAssertEqual(AssignmentKind.project.symbolName, "square.stack.3d.up.fill")
        XCTAssertEqual(AssignmentKind.test.symbolName, "checklist")
        XCTAssertEqual(AssignmentKind.exam.symbolName, "graduationcap.fill")
        XCTAssertEqual(AssignmentKind.other.symbolName, "folder.fill")
    }
    
    func testTeacherGroupCleaningAndLimits() throws {
        // Test empty string
        let empty = TeacherGroup(number: "", subject: "Math", note: "Note")
        XCTAssertEqual(empty.number, "")
        XCTAssertEqual(empty.subject, "Math")
        XCTAssertEqual(empty.note, "Note")
        
        // Test whitespace cleaning
        let withSpaces = TeacherGroup(number: "  ИС-21  ", subject: "  Computer Science  ", note: "  Important note  ")
        XCTAssertEqual(withSpaces.number, "ИС-21")
        XCTAssertEqual(withSpaces.subject, "Computer Science")
        XCTAssertEqual(withSpaces.note, "Important note")
        
        // Test length limits
        let longNumber = String(repeating: "A", count: 40)
        let longSubject = String(repeating: "B", count: 100)
        let longNote = String(repeating: "C", count: 400)
        
        let limited = TeacherGroup(number: longNumber, subject: longSubject, note: longNote)
        XCTAssertEqual(limited.number.count, TeacherGroup.maxNumberLength)
        XCTAssertEqual(limited.subject.count, TeacherGroup.maxSubjectLength)
        XCTAssertEqual(limited.note.count, TeacherGroup.maxNoteLength)
    }
    
    func testTeacherAssignmentCreationAndValidation() throws {
        let groupID = UUID()
        let now = Date()
        
        // Test valid assignment
        let valid = TeacherAssignment(
            groupID: groupID,
            title: "Test Assignment",
            kind: .homework,
            details: "Details here",
            dueDate: now,
            maxPoints: 100,
            isPublished: true,
            createdAt: now
        )
        
        XCTAssertEqual(valid.groupID, groupID)
        XCTAssertEqual(valid.title, "Test Assignment")
        XCTAssertEqual(valid.kind, .homework)
        XCTAssertEqual(valid.details, "Details here")
        XCTAssertEqual(valid.dueDate, now)
        XCTAssertEqual(valid.maxPoints, 100)
        XCTAssertTrue(valid.isPublished)
        XCTAssertEqual(valid.createdAt, now)
        
        // Test title and details trimming
        let withSpaces = TeacherAssignment(
            groupID: groupID,
            title: "  Assignment with spaces  ",
            details: "  Details with spaces  ",
            maxPoints: 1500
        )
        
        XCTAssertEqual(withSpaces.title, "Assignment with spaces")
        XCTAssertEqual(withSpaces.details, "Details with spaces")
        XCTAssertEqual(withSpaces.maxPoints, TeacherAssignment.maxPointsLimit)
        
        // Test points limits
        let negativePoints = TeacherAssignment(groupID: groupID, title: "Test", maxPoints: -50)
        XCTAssertEqual(negativePoints.maxPoints, 0)
        
        let tooManyPoints = TeacherAssignment(groupID: groupID, title: "Test", maxPoints: 2000)
        XCTAssertEqual(tooManyPoints.maxPoints, TeacherAssignment.maxPointsLimit)
    }
    
    func testTeacherJournalInitializationAndLimits() throws {
        let group1 = TeacherGroup(number: "ИС-21", subject: "Computer Science", note: "Group 1")
        let group2 = TeacherGroup(number: "ИС-22", subject: "Mathematics", note: "Group 2")
        
        let assignment1 = TeacherAssignment(groupID: group1.id, title: "Assignment 1", isPublished: true)
        let assignment2 = TeacherAssignment(groupID: group2.id, title: "Assignment 2", isPublished: false)
        let assignment3 = TeacherAssignment(groupID: group1.id, title: "Assignment 3", isPublished: true)
        
        // Test normal initialization
        let journal = TeacherJournal(
            groups: [group1, group2],
            assignments: [assignment1, assignment2, assignment3]
        )
        
        XCTAssertEqual(journal.groups.count, 2)
        XCTAssertEqual(journal.assignments.count, 3)
        XCTAssertEqual(journal.publishedCount, 2)
        XCTAssertEqual(journal.draftCount, 1)
        XCTAssertEqual(journal.overdueCount(now: Date()), 0)
        
        // Test group limits
        let tooManyGroups = (0..<110).map { TeacherGroup(number: "Group\($0)") }
        let limitedGroups = TeacherJournal(groups: tooManyGroups)
        XCTAssertEqual(limitedGroups.groups.count, TeacherJournal.maxGroups)
        
        // Test assignment limits - create assignments for both groups
        let tooManyAssignments = (0..<1100).map { index in 
            let groupID = index % 2 == 0 ? group1.id : group2.id
            return TeacherAssignment(groupID: groupID, title: "Assignment \(index)")
        }
        let limitedAssignments = TeacherJournal(groups: [group1, group2], assignments: tooManyAssignments)
        XCTAssertEqual(limitedAssignments.assignments.count, TeacherJournal.maxAssignments)
    }
    
    func testTeacherJournalGroupOperations() throws {
        var journal = TeacherJournal()
        _ = Date()
        
        // Test add group
        let group = journal.addGroup(number: "ИС-21", subject: "Computer Science", note: "Test group")
        XCTAssertNotNil(group)
        XCTAssertEqual(journal.groups.count, 1)
        XCTAssertEqual(group?.number, "ИС-21")
        
        // Test update group
        XCTAssertTrue(journal.updateGroup(id: group!.id, number: "ИС-22", subject: "Math", note: "Updated"))
        XCTAssertEqual(journal.groups.first?.number, "ИС-22")
        XCTAssertEqual(journal.groups.first?.subject, "Math")
        XCTAssertEqual(journal.groups.first?.note, "Updated")
        
        // Test update non-existent group
        XCTAssertFalse(journal.updateGroup(id: UUID(), number: "ИС-23", subject: "Physics", note: ""))
        
        // Test remove group
        XCTAssertTrue(journal.removeGroup(id: group!.id))
        XCTAssertEqual(journal.groups.count, 0)
    }
    
    func testTeacherJournalAssignmentOperations() throws {
        var journal = TeacherJournal()
        let group = journal.addGroup(number: "ИС-21", subject: "Computer Science")!
        
        // Test add assignment
        let assignment1 = journal.addAssignment(
            groupID: group.id,
            title: "Homework 1",
            kind: .homework,
            details: "Complete exercises 1-5",
            dueDate: Date().addingTimeInterval(86400),
            maxPoints: 100,
            isPublished: true
        )
        XCTAssertNotNil(assignment1)
        XCTAssertEqual(journal.assignments.count, 1)
        XCTAssertEqual(journal.publishedCount, 1)
        XCTAssertEqual(journal.draftCount, 0)
        
        // Test add draft assignment
        let assignment2 = journal.addAssignment(
            groupID: group.id,
            title: "Project",
            kind: .project,
            isPublished: false
        )
        XCTAssertNotNil(assignment2)
        XCTAssertEqual(journal.assignments.count, 2)
        XCTAssertEqual(journal.publishedCount, 1)
        XCTAssertEqual(journal.draftCount, 1)
        
        // Test update assignment
        var updated = assignment1!
        updated.title = "Updated Homework"
        updated.kind = .lab
        updated.maxPoints = 150
        XCTAssertTrue(journal.updateAssignment(updated))
        XCTAssertEqual(journal.assignments.first?.title, "Updated Homework")
        XCTAssertEqual(journal.assignments.first?.kind, .lab)
        XCTAssertEqual(journal.assignments.first?.maxPoints, 150)
        
        // Test update assignment with invalid group
        var invalid = assignment1!
        invalid.groupID = UUID()
        // The assignment should still be updated, but groupID should remain the same
        XCTAssertTrue(journal.updateAssignment(invalid))
        XCTAssertEqual(journal.assignments.first?.groupID, group.id)
        
        // Test set published status
        XCTAssertTrue(journal.setPublished(id: assignment2!.id, published: true))
        XCTAssertEqual(journal.publishedCount, 2)
        XCTAssertEqual(journal.draftCount, 0)
        
        // Test remove assignment
        XCTAssertTrue(journal.removeAssignment(id: assignment1!.id))
        XCTAssertEqual(journal.assignments.count, 1)
    }
    
    func testTeacherJournalAssignmentsForGroupSorting() throws {
        var journal = TeacherJournal()
        let group1 = journal.addGroup(number: "ИС-21", subject: "Computer Science")!
        let group2 = journal.addGroup(number: "ИС-22", subject: "Math")!
        
        let now = Date()
        let past = now.addingTimeInterval(-86400) // Yesterday
        let future = now.addingTimeInterval(86400) // Tomorrow
        
        // Add assignments for group1 in different states
        let publishedPast = journal.addAssignment(
            groupID: group1.id,
            title: "Past Due",
            dueDate: past,
            isPublished: true
        )!
        
        let publishedFuture = journal.addAssignment(
            groupID: group1.id,
            title: "Future Due",
            dueDate: future,
            isPublished: true
        )!
        
        let publishedNoDate = journal.addAssignment(
            groupID: group1.id,
            title: "No Due Date",
            isPublished: true
        )!
        
        let draft = journal.addAssignment(
            groupID: group1.id,
            title: "Draft",
            isPublished: false
        )!
        
        // Test sorting
        let assignments = journal.assignments(for: group1.id)
        XCTAssertEqual(assignments.count, 4)
        
        // Published assignments first, sorted by due date
        XCTAssertEqual(assignments[0].id, publishedPast.id) // Past due first
        XCTAssertEqual(assignments[1].id, publishedFuture.id) // Future due second
        XCTAssertEqual(assignments[2].id, publishedNoDate.id) // No date third
        XCTAssertEqual(assignments[3].id, draft.id) // Draft last
        
        // Test assignments for different group
        let group2Assignments = journal.assignments(for: group2.id)
        XCTAssertEqual(group2Assignments.count, 0)
    }
    
    func testTeacherJournalOverdueCount() throws {
        var journal = TeacherJournal()
        let group = journal.addGroup(number: "ИС-21", subject: "Computer Science")!
        
        let now = Date()
        let past = now.addingTimeInterval(-86400) // Yesterday
        let future = now.addingTimeInterval(86400) // Tomorrow
        
        // Add assignments
        _ = journal.addAssignment(
            groupID: group.id,
            title: "Past Due",
            dueDate: past,
            isPublished: true
        )!
        
        _ = journal.addAssignment(
            groupID: group.id,
            title: "Future Due",
            dueDate: future,
            isPublished: true
        )!
        
        _ = journal.addAssignment(
            groupID: group.id,
            title: "Draft Past",
            dueDate: past,
            isPublished: false
        )!
        
        _ = journal.addAssignment(
            groupID: group.id,
            title: "Draft Future",
            dueDate: future,
            isPublished: false
        )!
        
        // Test overdue count
        XCTAssertEqual(journal.overdueCount(now: now), 1) // Only publishedPast
        
        // Test with custom date
        let earlier = now.addingTimeInterval(-172800) // 2 days ago
        XCTAssertEqual(journal.overdueCount(now: earlier), 0) // None are overdue from earlier perspective
    }
    
    func testTeacherStoreLoadAndSave() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let testURL = tempDir.appendingPathComponent("test_teachers.json")
        
        defer {
            try? FileManager.default.removeItem(at: testURL)
        }
        
        // Test empty save/load
        let emptyJournal = TeacherJournal()
        XCTAssertNoThrow(try TeacherStore.save(emptyJournal, to: testURL))
        
        let loadedEmpty = TeacherStore.load(from: testURL)
        XCTAssertEqual(loadedEmpty.groups.count, 0)
        XCTAssertEqual(loadedEmpty.assignments.count, 0)
        
        // Test save/load with data
        var journal = TeacherJournal()
        let group = journal.addGroup(number: "ИС-21", subject: "Computer Science")!
        journal.addAssignment(
            groupID: group.id,
            title: "Test Assignment",
            kind: .homework,
            details: "Test details",
            dueDate: Date(),
            maxPoints: 100,
            isPublished: true
        )
        
        XCTAssertNoThrow(try TeacherStore.save(journal, to: testURL))
        let loaded = TeacherStore.load(from: testURL)
        
        XCTAssertEqual(loaded.groups.count, 1)
        XCTAssertEqual(loaded.assignments.count, 1)
        XCTAssertEqual(loaded.groups.first?.number, "ИС-21")
        XCTAssertEqual(loaded.assignments.first?.title, "Test Assignment")
        
        // Test file size limit
        let largeJournal = TeacherJournal(
            groups: (0..<50).map { TeacherGroup(number: "Group\($0)") },
            assignments: (0..<500).map { _ in 
                TeacherAssignment(
                    groupID: UUID(),
                    title: String(repeating: "A", count: 100),
                    details: String(repeating: "B", count: 1000)
                )
            }
        )
        XCTAssertNoThrow(try TeacherStore.save(largeJournal, to: testURL))
        
        // Test corrupted data
        let corruptedURL = tempDir.appendingPathComponent("corrupted_teachers.json")
        try "invalid json".write(to: corruptedURL, atomically: true, encoding: .utf8)
        
        let corrupted = TeacherStore.load(from: corruptedURL)
        XCTAssertEqual(corrupted.groups.count, 0)
        XCTAssertEqual(corrupted.assignments.count, 0)
        
        try? FileManager.default.removeItem(at: corruptedURL)
    }
    
    func testTeacherStoreFileLimit() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let largeDataURL = tempDir.appendingPathComponent("large_teachers.json")
        
        defer {
            try? FileManager.default.removeItem(at: largeDataURL)
        }
        
        // Create a file that exceeds the maximum size
        let largeData = Data(repeating: 0, count: TeacherStore.maximumFileBytes + 1)
        try largeData.write(to: largeDataURL)
        
        // Loading should return empty journal for oversized file
        let loaded = TeacherStore.load(from: largeDataURL)
        XCTAssertEqual(loaded.groups.count, 0)
        XCTAssertEqual(loaded.assignments.count, 0)
    }
    
    func testTeacherJournalCoding() throws {
        var original = TeacherJournal()
        let group = original.addGroup(number: "ИС-21", subject: "Computer Science")!
        original.addAssignment(
            groupID: group.id,
            title: "Test Assignment",
            kind: .homework,
            details: "Test details",
            dueDate: Date(),
            maxPoints: 100,
            isPublished: true
        )
        
        // Test encoding
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(original)
        
        // Test decoding
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(TeacherJournal.self, from: data)
        
        XCTAssertEqual(decoded.groups.count, original.groups.count)
        XCTAssertEqual(decoded.assignments.count, original.assignments.count)
        XCTAssertEqual(decoded.groups.first?.number, original.groups.first?.number)
        XCTAssertEqual(decoded.assignments.first?.title, original.assignments.first?.title)
    }
}
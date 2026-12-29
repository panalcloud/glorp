Class {
	#name : #GlorpCommandTest,
	#superclass : #TestCase,
	#category : #'Glorp-Unit-Tests-Tests'
}

{ #category : #tests }
GlorpCommandTest >> testBindingIndexResetsWhenReprintingRowBasedCommand [

	| session system row old bookTable command firstSQL firstIndex secondSQL |
	session := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: OraclePlatform new).
	system := session system.
	bookTable := system tableNamed: 'BOOK'.
	row := DatabaseRow newForTable: bookTable.
	old := DatabaseRow newForTable: bookTable.
	old at: (bookTable fieldNamed: 'ID') put: 6.
	old at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	old at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	old at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 3.
	old at: (bookTable fieldNamed: 'VERSION') put: 2.
	row at: (bookTable fieldNamed: 'ID') put: 6.
	row at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	row at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	row at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 4.
	row at: (bookTable fieldNamed: 'VERSION') put: 2.
	row withAllFieldsIn: old.
	command := UpdateCommand
		forRows: (Array with: row with: row copy)
		useBinding: true
		session: session.
	command bindingStartIndex: 5.
	firstSQL := command sqlString.
	firstIndex := command bindingIndex.
	self assert: firstIndex > 5.
	command row: command allRows second.
	secondSQL := command sqlString.
	self assert: secondSQL equals: firstSQL.
	self assert: command bindingIndex equals: firstIndex
]

{ #category : #tests }
GlorpCommandTest >> testBindingUpdatesOnlyChangedFieldsOnPostgreSQL [

	| session system row old bookTable command changedField |
	session := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: PostgreSQLPlatform new).
	system := session system.
	bookTable := system tableNamed: 'BOOK'.
	row := DatabaseRow newForTable: bookTable.
	old := DatabaseRow newForTable: bookTable.
	old at: (bookTable fieldNamed: 'ID') put: 6.
	old at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	old at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	old at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 3.
	old at: (bookTable fieldNamed: 'VERSION') put: 2.
	row at: (bookTable fieldNamed: 'ID') put: 6.
	row at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	row at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	row at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 4.
	row at: (bookTable fieldNamed: 'VERSION') put: 2.
	row withAllFieldsIn: old.
	command := UpdateCommand forRows: { row } useBinding: true session: session.
	changedField := bookTable fieldNamed: 'COPIES_IN_STOCK'.
	self assert: command shouldUpdateOnlyChangedFields.
	self assert: command fieldsNeedingUpdate asArray equals: { changedField }.
	self assert: command singleRowBindings size equals: 3.
	self assert: (command sqlString includesSubstring: 'SET COPIES_IN_STOCK = $1')
]

{ #category : #tests }
GlorpCommandTest >> testBoundLockedUpdateUsesDriverRowCount [

	| session system row old bookTable command accessor driver |
	session := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: PostgreSQLPlatform new).
	system := session system.
	bookTable := system tableNamed: 'BOOK'.
	row := DatabaseRow newForTable: bookTable.
	old := DatabaseRow newForTable: bookTable.
	old at: (bookTable fieldNamed: 'ID') put: 6.
	old at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	old at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	old at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 3.
	old at: (bookTable fieldNamed: 'VERSION') put: 2.
	row at: (bookTable fieldNamed: 'ID') put: 6.
	row at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	row at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	row at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 4.
	row at: (bookTable fieldNamed: 'VERSION') put: 2.
	row withAllFieldsIn: old.
	command := UpdateCommand forRows: { row } useBinding: true session: session.
	self assert: command needsRowCount.
	accessor := PharoDatabaseAccessor new.
	accessor currentLogin: (Login new database: PostgreSQLPlatform new).
	driver := P3DatabaseDriver new.
	driver instVarNamed: #rowCount put: 0.
	accessor databaseDriver: driver.
	accessor cursorFor: #() readStream command: command.
	self assert: command rowCount equals: 0
]

{ #category : #tests }
GlorpCommandTest >> testFieldsToUpdate [

	| command system row old bookTable session |
	session := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: OraclePlatform new).
	system := session system.
	bookTable := system tableNamed: 'BOOK'.
	row := DatabaseRow newForTable: bookTable.
	old := DatabaseRow newForTable: bookTable.
	old at: (bookTable fieldNamed: 'ID') put: 6.
	old at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	old at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	old at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 3.
	old at: (bookTable fieldNamed: 'VERSION') put: 2.

	row at: (bookTable fieldNamed: 'ID') put: 6.
	row at: (bookTable fieldNamed: 'TITLE') put: 'ABook'.
	row at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	row at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: 4.
	row at: (bookTable fieldNamed: 'VERSION') put: 2.
	row withAllFieldsIn: old.
	command := UpdateCommand forRows: (Array with: row) useBinding: false session: session.
	self assert: command shouldUpdateOnlyChangedFields.
	self assert: command singleRowBoundFields size equals: 2.
	self assert: command singleRowBindings isEmpty.
	command useBinding: true.
	self deny: command shouldUpdateOnlyChangedFields.
	self assert: command singleRowBoundFields size equals: 5.
	"The lock field is bound at the end"
	self assert: command singleRowBindings size equals: 6
]

{ #category : #tests }
GlorpCommandTest >> testPGSequenceBackupReserveDoesNotBindInlinedCount [

	| sequence session command |
	sequence := PGSequence new
		name: 'test_sequence';
		yourself.
	session := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: (PostgreSQLPlatform new useBinding: true; yourself)).
	command := sequence backupReserveCommand: 1000 in: session.
	self deny: command useBinding.
	self assert: command bindings isEmpty.
	self assert: (command sqlString includesSubstring: 'nextval(')
]

{ #category : #tests }
GlorpCommandTest >> testPGSequenceRebuildsCommandWhenBindingModeChanges [

	| sequence table unboundSession unboundCommand boundSession boundCommand |
	sequence := PGSequence new
		name: 'test_sequence';
		yourself.
	table := DatabaseTable named: 'test_table'.
	unboundSession := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: (PostgreSQLPlatform new useBinding: false; yourself)).
	unboundCommand := sequence tableSelectCommandFor: table in: unboundSession reserving: 1000.
	self deny: unboundCommand useBinding.
	self assert: (unboundCommand sqlString includesSubstring: 'limit 1000').
	self assert: unboundCommand bindings isEmpty.

	boundSession := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: (PostgreSQLPlatform new useBinding: true; yourself)).
	boundCommand := sequence tableSelectCommandFor: table in: boundSession reserving: 1000.
	self assert: boundCommand useBinding.
	self assert: (boundCommand sqlString includesSubstring: 'limit $1').
	self assert: boundCommand bindings equals: #( 1000 )
]

{ #category : #tests }
GlorpCommandTest >> testPostgreSQLDoesNotGroupWriteWhenBinding [

	| session table row1 row2 command platform |
	platform := PostgreSQLPlatform new.
	platform useBinding: true.
	session := GlorpDemoDescriptorSystem sessionForLogin: (Login new database: platform).
	table := session system tableNamed: 'GR_ADDRESS'.
	row1 := DatabaseRow newForTable: table.
	row1 atFieldNamed: 'ID' put: 1.
	row2 := DatabaseRow newForTable: table.
	row2 atFieldNamed: 'ID' put: 2.
	command := InsertCommand forRows: { row1. row2 } useBinding: true session: session.
	self deny: command shouldUseGroupWriting.
	platform useBinding: false.
	command useBinding: false.
	self assert: command shouldUseGroupWriting
]

{ #category : #tests }
GlorpCommandTest >> testSplittingInserts1 [

	| rows command subCommands |
	rows := Array with: DatabaseRow new.
	command := InsertCommand forRows: rows useBinding: false session: nil.
	subCommands := command subCommands.
	self assert: subCommands size equals: 1.
	self assert: subCommands first allRows size equals: 1.
	self assert: subCommands first allRows first identicalTo: rows first
]

{ #category : #tests }
GlorpCommandTest >> testSplittingInserts1000 [

	| rows command subCommands |
	rows := (Array new: 1000) atAllPut: DatabaseRow new.
	command := InsertCommand forRows: rows useBinding: false session: nil.
	subCommands := command subCommands.
	self assert: subCommands size equals: 1.
	self assert: subCommands first allRows size equals: 1000.
	self assert: subCommands first allRows first identicalTo: rows first
]

{ #category : #tests }
GlorpCommandTest >> testSplittingInserts1001 [

	| rows command subCommands |
	rows := (Array new: 1001) atAllPut: DatabaseRow new.
	rows at: rows size put: DatabaseRow new.
	command := InsertCommand forRows: rows useBinding: false session: nil.
	subCommands := command subCommands.
	self assert: subCommands size equals: 2.
	self assert: subCommands first allRows size equals: 1000.
	self assert: subCommands first allRows first identicalTo: rows first.
	self assert: subCommands last allRows size equals: 1.
	self assert: subCommands last allRows first identicalTo: rows last
]

{ #category : #tests }
GlorpCommandTest >> testSplittingInserts1003 [

	| rows command subCommands |
	rows := (Array new: 1003) atAllPut: DatabaseRow new.
	rows at: rows size put: DatabaseRow new.
	command := InsertCommand forRows: rows useBinding: false session: nil.
	subCommands := command subCommands.
	self assert: subCommands size equals: 2.
	self assert: subCommands first allRows size equals: 1000.
	self assert: subCommands first allRows first identicalTo: rows first.
	self assert: subCommands last allRows size equals: 3.
	self assert: subCommands last allRows last identicalTo: rows last.
	self assert: subCommands last allRows first identicalTo: rows first
]

{ #category : #tests }
GlorpCommandTest >> testSplittingInserts2 [

	| rows command subCommands |
	rows := Array with: DatabaseRow new with: DatabaseRow new.
	command := InsertCommand forRows: rows useBinding: false session: nil.
	subCommands := command subCommands.
	self assert: subCommands size equals: 1.
	self assert: subCommands first allRows size equals: 2.
	self assert: subCommands first allRows first identicalTo: rows first.
	self assert: subCommands first allRows last identicalTo: rows last
]

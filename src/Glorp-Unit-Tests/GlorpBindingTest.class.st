"
I test how a PharoDatabaseAccessor binds commands on PostgreSQL: binding is used only when the driver supports it, updates keep writing only changed fields, and rows that share their SQL run as one batch of bindings.

The accessor runs against a GlorpRecordingDriver, so the tests check the statements and values sent, without a database. The rows are BOOK rows of GlorpLockingDescriptorSystem, whose VERSION field is a lock key.
"
Class {
	#name : #GlorpBindingTest,
	#superclass : #TestCase,
	#instVars : [
		'session',
		'driver',
		'bookTable'
	],
	#category : #'Glorp-Unit-Tests-Tests'
}

{ #category : #private }
GlorpBindingTest >> bookRowId: anInteger title: aString copies: copies [
	"A BOOK row as read from the database, version 2"

	| row |
	row := DatabaseRow newForTable: bookTable.
	row at: (bookTable fieldNamed: 'ID') put: anInteger.
	row at: (bookTable fieldNamed: 'TITLE') put: aString.
	row at: (bookTable fieldNamed: 'DESCRIPTION') put: 'Stuff'.
	row at: (bookTable fieldNamed: 'COPIES_IN_STOCK') put: copies.
	row at: (bookTable fieldNamed: 'VERSION') put: 2.
	^ row
]

{ #category : #private }
GlorpBindingTest >> count: aSubstring in: aString [

	| count index |
	count := 0.
	index := 1.
	[ (index := aString findString: aSubstring startingAt: index) > 0 ] whileTrue: [
		count := count + 1.
		index := index + aSubstring size ].
	^ count
]

{ #category : #private }
GlorpBindingTest >> execute: aCommandClass rows: aCollectionOfRows [
	"Run a command for aCollectionOfRows through the session accessor and answer it"

	| command |
	command := aCommandClass forRows: aCollectionOfRows useBinding: session useBinding session: session.
	session accessor executeCommand: command.
	^ command
]

{ #category : #running }
GlorpBindingTest >> setUp [

	super setUp.
	session := GlorpLockingDescriptorSystem sessionForLogin: (Login new database: PostgreSQLPlatform new; yourself).
	driver := GlorpRecordingDriver new.
	session accessor databaseDriver: driver.
	bookTable := session system tableNamed: 'BOOK'
]

{ #category : #tests }
GlorpBindingTest >> testAccessorBindsOnlyWhenTheDriverSupportsIt [

	self assert: session platform useBinding.
	self assert: session useBinding.
	driver supportsBinding: false.
	self deny: session useBinding.
	session accessor databaseDriver: nil.
	self deny: session useBinding
]

{ #category : #tests }
GlorpBindingTest >> testInsertRowsRunAsOneBatch [
	"One INSERT statement with placeholders, and one row of values per row"

	self execute: InsertCommand rows: {
		self bookRowId: 1 title: 'A' copies: 1.
		self bookRowId: 2 title: 'B' copies: 2 }.
	self assert: driver calls size equals: 1.
	self assert: driver calls first first equals: #rows.
	self assert: (self count: 'INSERT' in: driver calls first second) equals: 1.
	self assert: driver calls first third size equals: 2.
	self assert: (driver calls first third collect: [ :each | each includes: 'B' ]) equals: #( false true )
]

{ #category : #tests }
GlorpBindingTest >> testInsertRowsWithoutBindingStillWriteEveryRow [
	"A driver without binding gets the rows as literal SQL, one INSERT per row in one string"

	driver supportsBinding: false.
	self execute: InsertCommand rows: {
		self bookRowId: 1 title: 'A' copies: 1.
		self bookRowId: 2 title: 'B' copies: 2 }.
	self assert: driver calls size equals: 1.
	self assert: driver calls first first equals: #simple.
	self assert: (self count: 'INSERT' in: driver calls first second) equals: 2.
	self assert: (driver calls first second includesSubstring: '''B''')
]

{ #category : #tests }
GlorpBindingTest >> testRowsRunOneAtATimeWhenTheDriverCannotBatch [

	driver supportsBindingRows: false.
	self execute: UpdateCommand rows: {
		self updateOfBook: 1 title: 'Title' copies: 4.
		self updateOfBook: 2 title: 'Title' copies: 5 }.
	self assert: (driver calls collect: [ :each | each first ]) asArray equals: #( #bound #bound ).
	self assert: (driver calls collect: [ :each | each third ]) asArray equals: #( #( 4 1 2 ) #( 5 2 2 ) )
]

{ #category : #tests }
GlorpBindingTest >> testSingleRowRunsBound [

	| command |
	command := self execute: UpdateCommand rows: { self updateOfBook: 1 title: 'Title' copies: 4 }.
	self assert: driver calls size equals: 1.
	self assert: driver calls first first equals: #bound.
	self assert: driver calls first third equals: #( 4 1 2 ).
	self assert: command succeeded
]

{ #category : #tests }
GlorpBindingTest >> testUpdateRowThatMissesItsLockFailsTheBatch [
	"A row whose version changed in the database updates 0 rows"

	| command |
	driver rowCountBlock: [ :values | values second = 2 ifTrue: [ 0 ] ifFalse: [ 1 ] ].
	command := self execute: UpdateCommand rows: {
		self updateOfBook: 1 title: 'Title' copies: 4.
		self updateOfBook: 2 title: 'Title' copies: 5.
		self updateOfBook: 3 title: 'Title' copies: 6 }.
	self assert: driver calls size equals: 1.
	self deny: command succeeded
]

{ #category : #tests }
GlorpBindingTest >> testUpdateRowsWithOtherSQLRunInOrderedBatches [
	"Rows run in their order. Each run of rows with the same SQL is one batch."

	self execute: UpdateCommand rows: {
		self updateOfBook: 1 title: 'Title' copies: 4.
		self updateOfBook: 2 title: 'Title' copies: 5.
		self updateOfBook: 3 title: 'Other' copies: 3.
		self updateOfBook: 4 title: 'Title' copies: 6 }.
	self assert: (driver calls collect: [ :each | each first ]) asArray equals: #( #rows #rows #rows ).
	self
		assert: (driver calls collect: [ :each | each third ]) asArray
		equals: #( #( #( 4 1 2 ) #( 5 2 2 ) ) #( #( 'Other' 3 2 ) ) #( #( 6 4 2 ) ) ).
	self assert: driver calls first second equals: driver calls last second.
	self deny: driver calls first second equals: (driver calls at: 2) second
]

{ #category : #tests }
GlorpBindingTest >> testUpdateRowsWithTheSameSQLRunAsOneBatch [

	| command |
	command := self execute: UpdateCommand rows: {
		self updateOfBook: 1 title: 'Title' copies: 4.
		self updateOfBook: 2 title: 'Title' copies: 5.
		self updateOfBook: 3 title: 'Title' copies: 6 }.
	self assert: driver calls size equals: 1.
	self assert: driver calls first first equals: #rows.
	self assert: (driver calls first second includesSubstring: '?').
	self assert: driver calls first third equals: #( #( 4 1 2 ) #( 5 2 2 ) #( 6 3 2 ) ).
	self assert: command succeeded
]

{ #category : #tests }
GlorpBindingTest >> testUpdatesWriteOnlyChangedFieldsWithBinding [
	"Writing all fields would overwrite values changed by others, and fire triggers on columns that did not change"

	| command |
	command := UpdateCommand
		forRows: { self updateOfBook: 6 title: 'Title' copies: 4 }
		useBinding: true
		session: session.
	self assert: command shouldUpdateOnlyChangedFields.
	self
		assert: (command singleRowBoundFields collect: [ :each | each name ]) asArray
		equals: #( 'COPIES_IN_STOCK' 'ID' ).
	self assert: command singleRowBindings equals: #( 4 6 2 )
]

{ #category : #private }
GlorpBindingTest >> updateOfBook: anInteger title: aString copies: copies [
	"A BOOK row read with title 'Title' and 3 copies, then changed to aString and copies"

	| row |
	row := self bookRowId: anInteger title: aString copies: copies.
	row withAllFieldsIn: (self bookRowId: anInteger title: 'Title' copies: 3).
	^ row
]

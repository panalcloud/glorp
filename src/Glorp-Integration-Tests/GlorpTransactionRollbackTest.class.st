"
I test what a database transaction rollback leaves in memory when units of work committed inside the transaction, as GlorpSession's class comment describes: each unit of work writes its rows, and the sender commits or rolls back the transaction later. After the rollback, objects must have the state they had before the transaction, objects inserted in it must leave the cache, and objects deleted in it must be back in the cache.

setUp commits one GlorpAddress (id 1001) and reads it into the cache; tearDown deletes the test rows.
"
Class {
	#name : #GlorpTransactionRollbackTest,
	#superclass : #GlorpTestCase,
	#instVars : [
		'session',
		'address'
	],
	#category : #'Glorp-Integration-Tests-Database'
}

{ #category : #support }
GlorpTransactionRollbackTest >> deleteTestRows [
	session accessor executeSQLStringNoResult: 'DELETE FROM GR_ADDRESS WHERE ID IN (1001, 1002)'
]

{ #category : #support }
GlorpTransactionRollbackTest >> readAddress: anInteger [
	"Read through the cache, as an application does."

	^ session readOneOf: GlorpAddress where: [ :each | each id = anInteger ]
]

{ #category : #running }
GlorpTransactionRollbackTest >> setUp [
	super setUp.
	session := GlorpSessionResource current newSession.
	self deleteTestRows.
	session transact: [ session register: (GlorpAddress new id: 1001; street: 'Before'; number: '1'; yourself) ].
	session reset.
	address := self readAddress: 1001
]

{ #category : #support }
GlorpTransactionRollbackTest >> streetInDatabase: anInteger [
	| rows |
	rows := session accessor executeSQLString: 'SELECT STREET FROM GR_ADDRESS WHERE ID = ' , anInteger printString.
	^ rows isEmpty ifTrue: [ nil ] ifFalse: [ rows first first ]
]

{ #category : #running }
GlorpTransactionRollbackTest >> tearDown [
	session isInTransaction ifTrue: [ session rollbackTransaction ].
	self deleteTestRows.
	session reset.
	session := nil.
	super tearDown
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testCommittedTransactionIsNotUndoneByALaterRollback [
	session beginTransaction.
	session inUnitOfWorkDo: [
		session register: address.
		address street: 'Committed' ].
	session commitTransaction.
	session beginTransaction.
	session rollbackTransaction.
	self assert: address street equals: 'Committed'.
	self assert: (self streetInDatabase: 1001) equals: 'Committed'
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testInTransactionDoGivesTheAccessorToAOneArgumentBlock [
	self assert: (session inTransactionDo: [ :each | each ]) identicalTo: session accessor
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testInTransactionDoRestoresObjectsWhenTheBlockFails [
	| inserted |
	inserted := GlorpAddress new id: 1002; street: 'Inserted'; number: '2'; yourself.
	[ session inTransactionDo: [
		session inUnitOfWorkDo: [
			session register: address.
			address street: 'Changed'.
			session register: inserted ].
		self error: 'failed after the unit of work' ] ]
		on: Error
		do: [ :error | error return: nil ].
	self deny: session isInTransaction.
	self assert: address street equals: 'Before'.
	self assert: (self streetInDatabase: 1001) equals: 'Before'.
	self deny: (session cacheContainsObjectForClass: GlorpAddress key: 1002)
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testRollbackPutsBackAnObjectDeletedByACommittedUnitOfWork [
	session beginTransaction.
	session inUnitOfWorkDo: [ session delete: address ].
	self deny: (session cacheContainsObjectForClass: GlorpAddress key: 1001).
	session rollbackTransaction.
	self assert: (self streetInDatabase: 1001) equals: 'Before'.
	self assert: (session cacheContainsObjectForClass: GlorpAddress key: 1001).
	self assert: (self readAddress: 1001) identicalTo: address
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testRollbackRemovesAnObjectInsertedByACommittedUnitOfWork [
	| inserted |
	inserted := GlorpAddress new id: 1002; street: 'Inserted'; number: '2'; yourself.
	session beginTransaction.
	session inUnitOfWorkDo: [ session register: inserted ].
	self assert: (self readAddress: 1002) identicalTo: inserted.
	session rollbackTransaction.
	self assert: (self streetInDatabase: 1002) isNil.
	self deny: (session cacheContainsObjectForClass: GlorpAddress key: 1002).
	self assert: (self readAddress: 1002) isNil
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testRollbackRestoresACollectionChangedByACommittedUnitOfWork [
	"A to-many collection that gained an object keeps its old contents, and the inserted object
	loses the sequence number the transaction gave it."

	| customer transactions originalSize added |
	customer := GlorpCustomer example1.
	customer id: 1001.
	session transact: [ session register: customer ].
	[ transactions := customer transactions.
	  originalSize := transactions size.
	  session beginTransaction.
	  session inUnitOfWorkDo: [
		session register: customer.
		added := GlorpBankTransaction new.
		customer addTransaction: added ].
	  self assert: (self transactionCountOf: customer) equals: originalSize + 1.
	  self deny: added id isNil.
	  session rollbackTransaction.
	  self assert: customer transactions identicalTo: transactions.
	  self assert: customer transactions size equals: originalSize.
	  self assert: (self transactionCountOf: customer) equals: originalSize.
	  self assert: added id isNil ]
		ensure: [
			session accessor executeSQLStringNoResult: 'DELETE FROM BANK_TRANS WHERE OWNER_ID = 1001'.
			session accessor executeSQLStringNoResult: 'DELETE FROM GR_CUSTOMER WHERE ID = 1001' ]
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testRollbackRestoresAnObjectWrittenByACommittedUnitOfWork [
	session beginTransaction.
	session inUnitOfWorkDo: [
		session register: address.
		address street: 'Changed' ].
	self assert: (self streetInDatabase: 1001) equals: 'Changed'.
	session rollbackTransaction.
	self assert: (self streetInDatabase: 1001) equals: 'Before'.
	self assert: address street equals: 'Before'.
	self assert: (self readAddress: 1001) identicalTo: address
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testRollbackRestoresTheStateBeforeTheFirstUnitOfWork [
	"Two units of work change the same object; the rollback goes back to the state before both."

	session beginTransaction.
	session inUnitOfWorkDo: [
		session register: address.
		address street: 'First' ].
	session inUnitOfWorkDo: [
		session register: address.
		address street: 'Second' ].
	session rollbackTransaction.
	self assert: address street equals: 'Before'.
	self assert: (self streetInDatabase: 1001) equals: 'Before'
]

{ #category : #tests }
GlorpTransactionRollbackTest >> testUnitOfWorkWithoutATransactionCommitsAsBefore [
	session inUnitOfWorkDo: [
		session register: address.
		address street: 'Own transaction' ].
	self deny: session isInTransaction.
	self assert: (self streetInDatabase: 1001) equals: 'Own transaction'.
	self assert: address street equals: 'Own transaction'
]

{ #category : #support }
GlorpTransactionRollbackTest >> transactionCountOf: aCustomer [
	^ (session accessor executeSQLString: 'SELECT COUNT(*) FROM BANK_TRANS WHERE OWNER_ID = ' , aCustomer id printString) first first
]

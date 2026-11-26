"
I keep what a GlorpSession needs to undo, in memory, the units of work that committed inside a database transaction that is still open. A committed UnitOfWork has written its rows and updated the session cache, but the transaction can still be rolled back; I make the memory follow the database then.

GlorpSession>>#commitUnitOfWork gives me each committed unit of work (#keepUndoOf:). I keep:
- objectTransaction: an ObjectTransaction with the oldest copy of every object registered in those units of work, so the state before the transaction wins when several units of work changed an object.
- newObjects: the objects they inserted.
- deletedObjects: the objects they deleted.

GlorpSession>>#rollbackTransaction sends me #restoreIn:, and GlorpSession>>#commitTransaction drops me. Transactions begun or ended on the accessor directly, not through the session, are not seen by me.
"
Class {
	#name : #GlorpTransactionUndo,
	#superclass : #Object,
	#instVars : [
		'objectTransaction',
		'newObjects',
		'deletedObjects'
	],
	#category : #'Glorp-UnitOfWork'
}

{ #category : #initialization }
GlorpTransactionUndo >> initialize [
	super initialize.
	objectTransaction := ObjectTransaction new.
	newObjects := IdentitySet new.
	deletedObjects := IdentitySet new
]

{ #category : #keeping }
GlorpTransactionUndo >> keepUndoOf: aUnitOfWork [
	"Keep the copies, inserts and deletes of aUnitOfWork, which has committed. A copy is kept only
	for an object I have no copy of yet, so the copy from the first unit of work stays."

	| undoMap |
	undoMap := objectTransaction undoMap.
	aUnitOfWork objectTransaction undoMap keysAndValuesDo: [ :original :copy |
		undoMap at: original ifAbsentPut: [ copy ] ].
	newObjects addAll: aUnitOfWork newObjects.
	deletedObjects addAll: aUnitOfWork deletedObjects
]

{ #category : #private }
GlorpTransactionUndo >> putBack: anObject in: aGlorpSession [
	| descriptor key |
	descriptor := aGlorpSession descriptorFor: anObject.
	descriptor ifNil: [ ^ self ].
	key := descriptor primaryKeyFor: anObject.
	key ifNil: [ ^ self ].
	(aGlorpSession cacheContainsObjectForClass: anObject class key: key)
		ifFalse: [ aGlorpSession cacheAt: key put: anObject ]
]

{ #category : #restoring }
GlorpTransactionUndo >> restoreIn: aGlorpSession [
	"Make memory match the database after the rollback. The inserted objects leave the cache first,
	while they still have the keys the transaction gave them. Then every kept object gets its copy's
	state back, which also clears those keys. Last, the deleted objects that were not inserted in the
	transaction go back into the cache with their restored keys."

	newObjects do: [ :each | aGlorpSession cacheRemoveObject: each ].
	objectTransaction abort.
	deletedObjects do: [ :each |
		(newObjects includes: each) ifFalse: [ self putBack: each in: aGlorpSession ] ]
]

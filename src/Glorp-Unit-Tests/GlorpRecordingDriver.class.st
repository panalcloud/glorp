"
I am a database driver for tests. I record each statement that a PharoDatabaseAccessor sends to me, with its bindings, and answer no data.

calls holds one array per statement: { #simple. sql }, { #bound. sql. values } or { #rows. sql. rowsOfValues }.
supportsBinding and supportsBindingRows say which execution protocols I accept (both true by default).
rowCountBlock, when set, answers the row count for a row of values; otherwise each statement changes 1 row.
"
Class {
	#name : #GlorpRecordingDriver,
	#superclass : #DatabaseDriver,
	#instVars : [
		'calls',
		'supportsBinding',
		'supportsBindingRows',
		'rowCount',
		'rowCountBlock'
	],
	#category : #'Glorp-Unit-Tests-Database'
}

{ #category : #executing }
GlorpRecordingDriver >> basicExecuteSQLString: aString [

	self calls add: { #simple. aString }.
	rowCount := 1.
	^ #() readStream
]

{ #category : #executing }
GlorpRecordingDriver >> basicExecuteSQLString: aString binding: aCollection [

	self calls add: { #bound. aString. aCollection asArray }.
	rowCount := self rowCountFor: aCollection asArray.
	^ #() readStream
]

{ #category : #executing }
GlorpRecordingDriver >> basicExecuteSQLString: aString bindingRows: aCollectionOfRows [

	| counts |
	self calls add: { #rows. aString. (aCollectionOfRows collect: [ :each | each asArray ]) asArray }.
	counts := aCollectionOfRows asArray collect: [ :each | self rowCountFor: each asArray ].
	rowCount := counts inject: 0 into: [ :sum :each | sum + each ].
	^ counts
]

{ #category : #accessing }
GlorpRecordingDriver >> calls [

	^ calls ifNil: [ calls := OrderedCollection new ]
]

{ #category : #testing }
GlorpRecordingDriver >> isConnected [

	^ true
]

{ #category : #accessing }
GlorpRecordingDriver >> rowCount [

	^ rowCount
]

{ #category : #accessing }
GlorpRecordingDriver >> rowCountBlock: aBlock [
	"aBlock answers the row count for a row of values"

	rowCountBlock := aBlock
]

{ #category : #private }
GlorpRecordingDriver >> rowCountFor: aRowOfValues [

	^ rowCountBlock ifNil: [ 1 ] ifNotNil: [ rowCountBlock value: aRowOfValues ]
]

{ #category : #testing }
GlorpRecordingDriver >> supportsBinding [

	^ supportsBinding ifNil: [ true ]
]

{ #category : #accessing }
GlorpRecordingDriver >> supportsBinding: aBoolean [

	supportsBinding := aBoolean
]

{ #category : #testing }
GlorpRecordingDriver >> supportsBindingRows [

	^ supportsBindingRows ifNil: [ true ]
]

{ #category : #accessing }
GlorpRecordingDriver >> supportsBindingRows: aBoolean [

	supportsBindingRows := aBoolean
]

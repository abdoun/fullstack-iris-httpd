Class User.Persons Extends (%Persistent, %JSON.Adaptor)
{

Property PersonID As %Integer [ Calculated, SqlComputeCode = {Set {*} = {ID} }, SqlComputed ];

Property Name As %String(MAXLEN = 50) [ Required ];

Property Username As %String(MAXLEN = 50) [ Required ];

Index UsernameIndex On Username [ Unique ];

Property Password As %String(MAXLEN = 128) [ Required ];

Storage Default
{
<Data name="PersonsDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
<Value name="4">
<Value>Password</Value>
</Value>
<Value name="5">
<Value>Username</Value>
</Value>
</Data>
<DataLocation>^User.PersonsD</DataLocation>
<DefaultData>PersonsDefaultData</DefaultData>
<IdLocation>^User.PersonsD</IdLocation>
<IndexLocation>^User.PersonsI</IndexLocation>
<StreamLocation>^User.PersonsS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}

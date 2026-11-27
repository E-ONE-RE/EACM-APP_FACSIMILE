@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@Endusertext: {
  Label: '###GENERATED Core Data Service Entity'
}
@Objectmodel: {
  Sapobjectnodetype.Name: '/EACM/BP_CACHE'
}
@AccessControl.authorizationCheck: #MANDATORY
define root view entity /EACM/C_BP_CACHE
  provider contract TRANSACTIONAL_QUERY
  as projection on /EACM/R_BP_CACHE
  association [1..1] to /EACM/R_BP_CACHE as _BaseEntity on $projection.BUSINESSPARTNER = _BaseEntity.BUSINESSPARTNER
{
  key BusinessPartner,
  FirstName,
  LastName,
  Land1,
  City,
  PostCode,
  Street,
  HouseNum,
  Region,
  Stceg,
  Stcd1,
  Stcd2,
  LastChangeDate,
  EccCustomer,
  @Semantics: {
    Systemdatetime.Localinstancelastchangedat: true
  }
  LocalLastChanged,
  @Semantics: {
    User.Createdby: true
  }
  Createdby,
  @Semantics: {
    Systemdatetime.Createdat: true
  }
  Createdat,
  @Semantics: {
    User.Lastchangedby: true
  }
  Changedby,
  @Semantics: {
    Systemdatetime.Lastchangedat: true
  }
  Changedat,
  _BaseEntity
}

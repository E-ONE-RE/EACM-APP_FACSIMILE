@AccessControl.authorizationCheck: #MANDATORY
@Metadata.allowExtensions: true
@ObjectModel.sapObjectNodeType.name: '/EACM/BP_CACHE'
@EndUserText.label: '###GENERATED Core Data Service Entity'
define root view entity /EACM/R_BP_CACHE
  as select from /EACM/BP_CACHE
{
  key business_partner as BusinessPartner,
  first_name as FirstName,
  last_name as LastName,
  land1 as Land1,
  city as City,
  post_code as PostCode,
  street as Street,
  house_num as HouseNum,
  region as Region,
  stceg as Stceg,
  stcd1 as Stcd1,
  stcd2 as Stcd2,
  last_change_date as LastChangeDate,
  ecc_customer as EccCustomer,
  @Semantics.systemDateTime.localInstanceLastChangedAt: true
  local_last_changed as LocalLastChanged,
  @Semantics.user.createdBy: true
  createdby as Createdby,
  @Semantics.systemDateTime.createdAt: true
  createdat as Createdat,
  @Semantics.user.lastChangedBy: true
  changedby as Changedby,
  @Semantics.systemDateTime.lastChangedAt: true
  changedat as Changedat
}

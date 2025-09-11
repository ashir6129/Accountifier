import { ConnectorConfig } from 'firebase/data-connect';

export const connectorConfig: ConnectorConfig;

export type TimestampString = string;
export type UUIDString = string;
export type Int64String = string;
export type DateString = string;




export interface Attachment_Key {
  id: UUIDString;
  __typename?: 'Attachment_Key';
}

export interface AuditLog_Key {
  id: UUIDString;
  __typename?: 'AuditLog_Key';
}

export interface CP100Remittance_Key {
  id: UUIDString;
  __typename?: 'CP100Remittance_Key';
}

export interface CP99Remittance_Key {
  id: UUIDString;
  __typename?: 'CP99Remittance_Key';
}

export interface Remittance_Key {
  id: UUIDString;
  __typename?: 'Remittance_Key';
}

export interface User_Key {
  id: UUIDString;
  __typename?: 'User_Key';
}


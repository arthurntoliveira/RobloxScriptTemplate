--!strict

-- The subset of the ProfileStore API used by DataService, typed for strict mode.

export type Connection = {
	Disconnect: (self: Connection) -> (),
}

export type Profile<T> = {
	Data: T,
	LastSavedData: T,
	OnSessionEnd: {
		Connect: (self: any, callback: () -> ()) -> Connection,
	},
	OnAfterSave: {
		Connect: (self: any, callback: (lastSavedData: T) -> ()) -> Connection,
		Wait: (self: any) -> T,
	},
	IsActive: (self: Profile<T>) -> boolean,
	AddUserId: (self: Profile<T>, userId: number) -> (),
	Reconcile: (self: Profile<T>) -> (),
	Save: (self: Profile<T>) -> (),
	EndSession: (self: Profile<T>) -> (),
}

export type Store<T> = {
	Mock: Store<T>,
	StartSessionAsync: (self: Store<T>, key: string, params: { Cancel: () -> boolean }?) -> Profile<T>?,
}

export type Module = {
	New: <T>(name: string, template: T) -> Store<T>,
	OnError: {
		Connect: (self: any, callback: (message: string, storeName: string, profileKey: string) -> ()) -> Connection,
	},
	OnCriticalToggle: {
		Connect: (self: any, callback: (isCritical: boolean) -> ()) -> Connection,
	},
}

return table.freeze({})

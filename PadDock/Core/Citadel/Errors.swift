// Adapted from Citadel ae8562f (MIT), copyright 2022 Orlandos. See Dashboard/Citadel-LICENSE.txt.
public enum SSHChannelError: Error {
    case invalidDataType
}

public enum SSHExecError: Error {
    case commandExecFailed
    case invalidChannelType
    case invalidData
}

public enum SFTPError: Error {
    case unknownMessage
    case invalidPayload(type: SFTPMessageType)
    case invalidResponse
    case noResponseTarget
    case connectionClosed
    case missingResponse
    case fileHandleInvalid
    case errorStatus(SFTPMessage.Status)
    case unsupportedVersion(SFTPProtocolVersion)
}

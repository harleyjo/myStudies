using System;
using System.Security.Cryptography;
using System.Text;

public static class ClerkJwtVerifier
{
    public static bool VerifyRs256(string signingInput, string signature, byte[] modulus, byte[] exponent)
    {
        if (modulus == null || modulus.Length == 0 || exponent == null || exponent.Length == 0)
        {
            return false;
        }

        RSAParameters parameters = new RSAParameters
        {
            Modulus = modulus,
            Exponent = exponent
        };
        byte[] signatureBytes = DecodeBase64Url(signature);
        byte[] signingBytes = Encoding.ASCII.GetBytes(signingInput);

        using (RSACryptoServiceProvider rsa = new RSACryptoServiceProvider())
        {
            rsa.PersistKeyInCsp = false;
            rsa.ImportParameters(parameters);
            return rsa.VerifyData(signingBytes, CryptoConfig.MapNameToOID("SHA256"), signatureBytes);
        }
    }

    private static byte[] DecodeBase64Url(string value)
    {
        string base64 = value.Replace('-', '+').Replace('_', '/');
        switch (base64.Length % 4)
        {
            case 2:
                base64 += "==";
                break;
            case 3:
                base64 += "=";
                break;
            case 1:
                throw new FormatException("Invalid base64url signature.");
        }

        return Convert.FromBase64String(base64);
    }
}
